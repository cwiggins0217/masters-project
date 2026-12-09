#!/usr/bin/env perl
#use: perl attack/scripts/buid-catalog.pl \
#         attack/data/enterprise-attack-20.1.json \
#         attack/generated/attack-catalog.xml

use strict;
use warnings;

use JSON::PP;
use XML::LibXML;

my ($input, $output) = @ARGV;

die "Usage: $0 INPUT.json OUTPUT.xml\n"
    unless defined $input && defined $output;

# Load the upstream STIX bundle.

open my $fh, '<:raw', $input or die "$input: $!";

my $raw = do {
    local $/;
    <$fh>;
};

close $fh;

my $bundle = decode_json($raw);

# Initialize the XML document.

my $doc = XML::LibXML::Document->new(
    '1.0', 'UTF-8'
);

my $root = $doc->createElement('attack-catalog');

$root->setAttribute('domain', 'enterprise-attack');
$root->setAttribute('source', $input);

$doc->setDocumentElement($root);

my $count = 0;

# Extract active techniques.

for my $obj (@{$bundle->{objects}}) {

    next unless $obj->{type} eq 'attack-pattern';
    next if $obj->{revoked};
    next if $obj->{x_mitre_deprecated};

    my ($ref) = grep {
        $_->{source_name} eq 'mitre-attack'
            && defined $_->{external_id}
    } @{$obj->{external_references} // []};

    next unless $ref;

    my $technique = $root->addNewChild(
        undef, 'technique'
    );

    $technique->setAttribute(
        'id', $ref->{external_id}
    );

    $technique->setAttribute(
        'stix-id', $obj->{id}
    );

    $technique->appendTextChild(
        'name', $obj->{name}
    );

    $technique->appendTextChild(
        'description', $obj->{description} // ''
    );

    $technique->appendTextChild(
        'url', $ref->{url} // ''
    );

    $technique->appendTextChild(
        'version', $obj->{x_mitre_version} // ''
    );

    $technique->appendTextChild(
        'modified', $obj->{modified} // ''
    );

    for my $phase (@{$obj->{kill_chain_phases} // []}) {
        next unless $phase->{kill_chain_name}
            eq 'mitre-attack';

        $technique->appendTextChild(
            'tactic', $phase->{phase_name}
        );
    }

    for my $platform (@{$obj->{x_mitre_platforms} // []}) {
        $technique->appendTextChild(
            'platform', $platform
        );
    }

    $count++;
}

$root->setAttribute('count', $count);

$doc->toFile($output, 1);

print "Extracted $count active techniques\n";
print "Generated $output\n";
