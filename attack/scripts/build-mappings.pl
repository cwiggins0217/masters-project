#!/usr/bin/env perl

use strict;
use warnings;
use JSON::PP;
use XML::LibXML;

my ($controls_file, $techniques_file,
    $mappings_file, $catalog_file,
    $output) = @ARGV;

die "Usage: $0 CONTROLS TECHNIQUES MAPPINGS CATALOG OUTPUT\n"
    unless @ARGV == 5;

# Load a STIX JSON bundle.

sub load_bundle {
    my ($path) = @_;

    open my $fh, '<:raw', $path
        or die "$path: $!";

    local $/;
    my $data = decode_json(<$fh>);

    close $fh;

    return $data->{objects};
}

# Normalize whitespace in control identifiers.
# AC-6 (2) becomes AC-6(2).

sub normalize_control {
    my ($id) = @_;

    $id = uc($id);
    $id =~ s/\s+//g;

    return $id;
}

# Retrieve an external reference identifier.

sub external_id {
    my ($object, $source) = @_;

    for my $ref (@{$object->{external_references} // []}) {
        next unless ($ref->{source_name} // '') eq $source;

        return $ref->{external_id}
            if defined $ref->{external_id};
    }

    return;
}

# Index NIST controls by STIX ID.

my %controls;

for my $obj (@{load_bundle($controls_file)}) {

    next unless $obj->{type} eq 'course-of-action';

    my $id = external_id(
        $obj, 'NIST 800-53 Revision 4'
    );

    next unless defined $id;

    $controls{$obj->{id}} = {
        id   => normalize_control($id),
        name => $obj->{name}
    };
}

# Index historical ATT&CK techniques.

my %historical;

for my $obj (@{load_bundle($techniques_file)}) {

    next unless $obj->{type} eq 'attack-pattern';

    my $id = external_id($obj, 'mitre-attack');

    next unless defined $id;

    $historical{$obj->{id}} = $id;
}

# Index active techniques from the current XML catalog.

my $catalog = XML::LibXML->load_xml(
    location => $catalog_file
);

my %active;

for my $node ($catalog->findnodes(
    '/attack-catalog/technique'
)) {
    $active{$node->getAttribute('id')} =
        $node->getAttribute('stix-id');
}

# Initialize the output document.

my $doc = XML::LibXML::Document->new(
    '1.0', 'UTF-8'
);

my $root = $doc->createElement('control-mappings');

$root->setAttribute('framework', 'nist800-53-r4');
$root->setAttribute('source', 'CTID');
$root->setAttribute('mapping-attack-version', '12.1');
$root->setAttribute('catalog-attack-version', '20.1');

$doc->setDocumentElement($root);

my %control_nodes;
my %seen;
my %stats;

# Resolve mapping relationships.

for my $rel (@{load_bundle($mappings_file)}) {

    next unless $rel->{type} eq 'relationship';

    $stats{total}++;

    unless ($rel->{relationship_type} eq 'mitigates') {
        $stats{unsupported}++;
        next;
    }

    my $control = $controls{$rel->{source_ref}};

    unless ($control) {
        $stats{missing_control}++;
        next;
    }

    my $tid = $historical{$rel->{target_ref}};

    unless (defined $tid) {
        $stats{missing_historical}++;
        next;
    }

    unless (exists $active{$tid}) {
        $stats{not_active}++;
        next;
    }

    # Require consistent STIX identity across releases.

    unless ($active{$tid} eq $rel->{target_ref}) {
        $stats{identity_mismatch}++;
        next;
    }

    my $cid = $control->{id};

    # Avoid duplicate control-to-technique mappings.

    if ($seen{$cid}{$tid}++) {
        $stats{duplicate}++;
        next;
    }

    # Create one XML element per NIST control.

    unless (exists $control_nodes{$cid}) {

        my $node = $root->addNewChild(
            undef, 'control'
        );

        $node->setAttribute('id', $cid);

        $node->appendTextChild(
            'name', $control->{name}
        );

        $control_nodes{$cid} = $node;
    }

    # Append the resolved technique association.

    my $mapping = $control_nodes{$cid}->addNewChild(
        undef, 'mapping'
    );

    $mapping->setAttribute('technique-id', $tid);

    $mapping->setAttribute(
        'relationship', $rel->{relationship_type}
    );

    $mapping->setAttribute(
        'relationship-id', $rel->{id}
    );

    $mapping->setAttribute(
        'control-stix-id', $rel->{source_ref}
    );

    $mapping->setAttribute(
        'technique-stix-id', $rel->{target_ref}
    );

    if (defined $rel->{description}) {
        $mapping->appendTextChild(
            'description', $rel->{description}
        );
    }

    $stats{resolved}++;
}

$root->setAttribute(
    'mapping-count', $stats{resolved} // 0
);

$root->setAttribute(
    'control-count', scalar keys %control_nodes
);

$doc->toFile($output, 1);

# Report processing statistics.

printf "NIST controls indexed:      %d\n",
    scalar keys %controls;

printf "Historical techniques:      %d\n",
    scalar keys %historical;

printf "Active techniques:          %d\n",
    scalar keys %active;

for my $key (qw(
    total resolved unsupported missing_control
    missing_historical not_active
    identity_mismatch duplicate
)) {
    printf "%-28s %d\n", "$key:", $stats{$key} // 0;
}

printf "Mapped controls:            %d\n",
    scalar keys %control_nodes;

print "Generated $output\n";
