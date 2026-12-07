#!/usr/bin/env perl

use strict;
use warnings;
use XML::LibXML;

my ($map_file, $cat_file, @controls) = @ARGV;

die "Usage: $0 MAP.xml CAT.xml CONTROL...\n"
    unless @controls;

my $map = XML::LibXML->load_xml(
    location => $map_file
);

my $cat = XML::LibXML->load_xml(
    location => $cat_file
);

my %linux;
my %matches;
my %seen;

# Index Linux-compatible techniques.

for my $node ($cat->findnodes(
    "/attack-catalog/technique[platform='Linux']"
)) {
    my $id = $node->getAttribute('id');

    $linux{$id} = $node->findvalue('name');
}

# Count associations across distinct controls.

for my $cid (@controls) {

    next if $seen{$cid}++;

    for my $control ($map->findnodes(
        '/control-mappings/control'
    )) {
        next unless $control->getAttribute('id') eq $cid;

        for my $mapping ($control->findnodes('mapping')) {

            my $tid = $mapping->getAttribute(
                'technique-id'
            );

            next unless exists $linux{$tid};

            $matches{$tid}{$cid} = 1;
        }
    }
}

# Rank by the number of matching controls.

my @ranked = sort {
    scalar(keys %{$matches{$b}})
        <=>
    scalar(keys %{$matches{$a}})
        ||
    $a cmp $b
} keys %matches;

my $total_controls = scalar keys %seen;

printf "%-12s %-8s %-8s %s\n",
    'Technique', 'Matches', 'Score', 'Name';

for my $tid (@ranked) {

    my $count = scalar keys %{$matches{$tid}};

    printf "%-12s %-8s %-8.2f %s\n",
        $tid,
        "$count/$total_controls",
        $count / $total_controls,
        $linux{$tid};
}
