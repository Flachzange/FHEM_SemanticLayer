# SPDX-License-Identifier: GPL-2.0-or-later
package FHEM::SemanticLayer::Provider::Generic;
use strict;
use warnings;
use Exporter 'import';
our @EXPORT_OK = qw(io_relation);

sub io_relation {
    my ($internals, $names) = @_;
    my $target = $internals->{IODev};
    return unless defined $target && !ref($target) && length($target);
    return {type => 'ioDevice', target => $target, source => 'Internals.IODev',
            status => exists $names->{$target} ? 'resolved' : 'unresolved'};
}
1;
