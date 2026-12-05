# SPDX-License-Identifier: GPL-2.0-or-later
package main;
use strict;
use warnings;
use JSON::PP ();
use FHEM::SemanticLayer::Engine qw(analyze_inventory search_inventory);
use FHEM::SemanticLayer::Adapter qw(build_snapshot metadata_text);
our (%defs, %attr, %cmds, $fhemForked, $unicodeEncoding);

sub SemanticLayer_Initialize {
    my ($hash) = @_;
    $hash->{DefFn} = 'SemanticLayer_Define';
    $hash->{GetFn} = 'SemanticLayer_Get';
    $hash->{AttrList} = '';
    $cmds{semanticSearch} = {
        Fn => 'CommandSemanticSearch',
        Hlp => '<device> <filters>,search classified reading metadata',
    };
    return;
}

sub SemanticLayer_Define {
    my ($hash, $def) = @_;
    my @args = split /\s+/, $def;
    return 'Usage: define <name> SemanticLayer [profiles]' unless @args == 2 || @args == 3;
    my $profile = $args[2] // 'none';
    return 'Invalid profiles (use none or comma-separated matter-fork,enocean,bdkm,doif)'
        unless eval { analyze_inventory({Results => []}, profile => $profile); 1 };
    $hash->{helper}{profile} = $profile;
    return undef;
}

sub SemanticLayer_Get {
    my ($hash, $name, $cmd, @args) = @_;
    my $help = 'Unknown argument, choose one of inventory:noArg coverage:noArg device relations search';
    return $help unless defined($cmd) && $cmd =~ /\A(?:inventory|coverage|device|relations|search)\z/;
    my $targeted = $cmd eq 'device' || $cmd eq 'relations';
    return "Usage: get $name $cmd" . ($targeted ? ' <device>' : '')
        unless $cmd eq 'search' || @args == ($targeted ? 1 : 0);

    return SemanticLayer_Query($hash->{CL}, $hash, $name, $cmd, @args);
}

# Native command with its own FHEM allowedCommands permission. Never
# dispatch a device-specific GET, evaluate a devspec or run a command chain.
sub CommandSemanticSearch {
    my ($cl, $param) = @_;
    my ($name, @args) = split /[ \t]+/, $param;
    return 'Usage: semanticSearch <SemanticLayer device> <filters>'
        unless defined($name) && $name =~ /\A[A-Za-z0-9_.-]+\z/ && @args;
    # Check the literal device in the same child snapshot that is queried.
    my $hash = $defs{$name};
    return 'SemanticLayer: target not available'
        unless $hash && ($hash->{TYPE} // '') eq 'SemanticLayer'
            && !$hash->{TEMPORARY} && !IsIgnored($name)
            && Authorized($cl, 'devicename', $name, 1);
    return SemanticLayer_Query($cl, $hash, $name, 'search', @args);
}

sub SemanticLayer_Query {
    my ($cl, $hash, $name, $cmd, @args) = @_;
    my $targeted = $cmd eq 'device' || $cmd eq 'relations';
    # FHEMWEB falls back to the main process if fork fails. Fail closed,
    # including for a single-device query (relations need the whole inventory).
    return 'SemanticLayer requires FHEMWEB XHR=1&asyncCmd=1'
        unless $fhemForked && ref($cl) eq 'HASH' && $cl->{isChild}
            && ($cl->{TYPE} // '') eq 'FHEMWEB' && $cl->{SNAME};

    # This first interface exposes global relationship metadata. Require
    # authorization for the whole persistent device population rather than
    # leaking names through edges or cached reading names on a partial view.
    my @names;
    for my $device (sort keys %defs) {
        next if $defs{$device}{TEMPORARY};
        return 'SemanticLayer requires unrestricted device authorization'
            unless Authorized($cl, 'devicename', $device, 1);
        push @names, $device unless IsIgnored($device);
    }
    return 'SemanticLayer: device not in inventory'
        if $targeted && !grep { $_ eq $args[0] } @names;

    my %filters;
    if ($cmd eq 'search') {
        return "Usage: semanticSearch $name property=<value> [subject=<value>] [role=<value>] [type=<value>] [room=<value>] [offset=0] [limit=25]"
            unless @args && @args <= 7;
        for my $arg (@args) {
            return 'SemanticLayer: invalid or duplicate search filter'
                unless $arg =~ /\A([a-z]+)=(.{1,512})\z/ && !exists $filters{$1};
            my ($key, $value) = ($1, $2);
            my $decoded = eval { metadata_text($value, $unicodeEncoding) };
            return 'SemanticLayer: invalid UTF-8 search filter' if $@;
            $filters{$key} = $decoded;
        }
        # Validate before building the snapshot, in the same child process.
        my $valid = eval { search_inventory({devices => []}, \%filters); 1 };
        return "SemanticLayer: $@" unless $valid;
    }
    my $snapshot = eval { build_snapshot(\%defs, \%attr, \@names, $unicodeEncoding) };
    return 'SemanticLayer: invalid metadata encoding or structure' if $@;
    my $result = analyze_inventory($snapshot, profile => $hash->{helper}{profile} // 'none');
    my $response = $result;
    if ($cmd eq 'search') {
        $response = search_inventory($result, \%filters);
    } elsif ($cmd ne 'inventory') {
        $response = {schemaVersion => $result->{schemaVersion}, profile => $result->{profile}};
        if ($cmd eq 'coverage') {
            $response->{coverage} = $result->{coverage};
        } else {
            my ($device) = grep { $_->{name} eq $args[0] } @{$result->{devices}};
            if ($cmd eq 'device') {
                $response->{device} = $device;
            } else {
                $response->{device} = $device->{name};
                $response->{outgoing} = $device->{relations};
                $response->{incoming} = [map {
                    my $source = $_->{name};
                    map { +{%$_, sourceDevice => $source} }
                        grep { $_->{target} eq $device->{name} && ($_->{reason} // '') ne 'dynamicTarget' }
                        @{$_->{relations}}
                } @{$result->{devices}}];
                $response->{referenceHints} = $device->{referenceHints} if exists $device->{referenceHints};
            }
        }
    }
    # ASCII JSON avoids double encoding by FHEMWEB's response encoder.
    return JSON::PP->new->ascii->canonical->encode($response);
}
1;

=pod
=item helper
=item summary Read-only semantic metadata via asynchronous FHEMWEB requests
=begin html
<a id="SemanticLayer"></a>
<h3>SemanticLayer</h3>
<p>Experimental read-only device and reading semantics. No polling, timers or events.</p>
<a id="SemanticLayer-define"></a>
<h4>Define</h4>
<code>define &lt;name&gt; SemanticLayer [profiles]</code>
<p>Profiles: none (default), or comma-separated matter-fork,enocean,bdkm,doif. Enable only compatible module implementations.</p>
<a id="SemanticLayer-get"></a>
<h4>Get</h4>
<ul>
<li>inventory: full semantic inventory.</li>
<li>coverage: coverage counters.</li>
<li>device &lt;name&gt;: one device.</li>
<li>relations &lt;name&gt;: incoming and outgoing references.</li>
<li>search property=&lt;value&gt; [subject=&lt;value&gt;] [role=&lt;value&gt;] [type=&lt;value&gt;] [room=&lt;value&gt;] [offset=0] [limit=25]: exact filters on classified points; property, subject or role required. Room is a single whitespace-free FHEM room label. Limit 1–50. No live values.</li>
</ul>
<p>For a restricted HTTP API, <code>semanticSearch &lt;SemanticLayer device&gt; &lt;filters&gt;</code> is equivalent to the search get, but has its own allowedCommands permission. No general get permission is needed. The command accepts only an exact SemanticLayer device name and does not dispatch device-specific GETs. It retains the full-device authorization requirement.</p>
<p>All data queries require FHEMWEB with XHR=1 and asyncCmd=1 and unrestricted device authorization. Synchronous requests are rejected. Returns JSON on success; normal FHEM command error text otherwise.</p>
=end html
=begin html_DE
<a id="SemanticLayer"></a>
<h3>SemanticLayer</h3>
<p>Experimentelle, rein lesende Geräte- und Reading-Semantik. Keine Abfragen von Hardware, Timer oder Ereignisabonnements.</p>
<a id="SemanticLayer-define"></a>
<h4>Define</h4>
<code>define &lt;name&gt; SemanticLayer [profiles]</code>
<p>Profile: none (Standard) oder kommagetrennt matter-fork,enocean,bdkm,doif. Nur kompatible Modulimplementierungen aktivieren.</p>
<a id="SemanticLayer-get"></a>
<h4>Get</h4>
<ul>
<li>inventory: vollständiges semantisches Inventar.</li>
<li>coverage: Abdeckungsstatistik.</li>
<li>device &lt;name&gt;: ein Gerät.</li>
<li>relations &lt;name&gt;: ein- und ausgehende Referenzen.</li>
<li>search property=&lt;value&gt; [subject=&lt;value&gt;] [role=&lt;value&gt;] [type=&lt;value&gt;] [room=&lt;value&gt;] [offset=0] [limit=25]: exakte Filter klassifizierter Readings; property, subject oder role erforderlich. Room ist ein FHEM-Raumname ohne Leerzeichen. Limit 1–50. Keine Livewerte.</li>
</ul>
<p>Für eine eingeschränkte HTTP-API entspricht <code>semanticSearch &lt;SemanticLayer-Gerät&gt; &lt;Filter&gt;</code> der Suchabfrage, besitzt aber eine eigene allowedCommands-Berechtigung. Keine allgemeine get-Freigabe erforderlich. Nur exakte SemanticLayer-Gerätenamen, keine Weiterleitung an Geräte-GETs. Die uneingeschränkte Geräteberechtigung bleibt erforderlich.</p>
<p>Alle Datenabfragen benötigen FHEMWEB mit XHR=1 und asyncCmd=1 sowie uneingeschränkte Geräteberechtigung. Synchrone Aufrufe werden abgewiesen. JSON bei Erfolg, sonst FHEM-Fehlertext.</p>
=end html_DE
=cut
