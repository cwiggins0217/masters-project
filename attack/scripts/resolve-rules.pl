#!/usr/bin/env perl

use strict;
use warnings;
use XML::LibXML;

my ($xccdf, $map_file, $cat_file,
    $output, @requested_rules) = @ARGV;

die "Usage: $0 XCCDF MAP CATALOG OUTPUT [RULE...]\n"
    unless @ARGV >= 4;

my $scan = XML::LibXML->load_xml(
    location => $xccdf
);

my $map = XML::LibXML->load_xml(
    location => $map_file
);

my $cat = XML::LibXML->load_xml(
    location => $cat_file
);

my $xc = XML::LibXML::XPathContext->new($scan);

$xc->registerNs(
    'xccdf',
    'http://checklists.nist.gov/xccdf/1.2'
);

my %controls;
my %techniques;
my %requested = map { $_ => 1 } @requested_rules;

# Normalize NIST control identifiers.

sub normalize_control {
    my ($id) = @_;

    $id = uc($id);
    $id =~ s/\s+//g;

    return $id;
}

# Index the control mappings.

for my $node ($map->findnodes(
    '/control-mappings/control'
)) {
    my $id = $node->getAttribute('id');

    $controls{$id} = $node;
}

# Index Linux-compatible techniques.

for my $node ($cat->findnodes(
    "/attack-catalog/technique[platform='Linux']"
)) {
    my $id = $node->getAttribute('id');

    $techniques{$id} = $node;
}

# Initialize the output XML document.

my $doc = XML::LibXML::Document->new(
    '1.0', 'UTF-8'
);

my $root = $doc->createElement('attack-context');

$root->setAttribute('schema', '1.0');
$root->setAttribute('platform', 'Linux');
$root->setAttribute('attack-version', '20.1');
$root->setAttribute('mapping-version', '12.1');
$root->setAttribute('framework', 'nist800-53-r4');

$doc->setDocumentElement($root);

my %processed;
my $rule_count = 0;
my $candidate_count = 0;

# Process the XCCDF rules.

for my $rule ($xc->findnodes('//xccdf:Rule')) {

    my $rid = $rule->getAttribute('id');

    next unless length $rid;

    next if %requested && !$requested{$rid};
    next if $processed{$rid}++;

    my %resolved;
    my %matches;
    my %references;

    my $out = $root->addNewChild(
        undef, 'rule'
    );

    $out->setAttribute('id', $rid);

    # Extract NIST Revision 4 references.

    for my $ref ($xc->findnodes(
        "xccdf:reference[contains(\@href,'800-53r4')]",
        $rule
    )) {
        my $original = normalize_control(
            $ref->textContent
        );

        next unless length $original;
        next if $references{$original}++;

        my $cid = $original;
        my $method = 'exact';

        # Fall back to the parent control.

        unless (exists $controls{$cid}) {

            $cid =~ s/\(.*$//;
            $method = 'parent';
        }

        # Preserve resolution provenance.

        my $source = $out->addNewChild(
            undef, 'control-reference'
        );

        $source->setAttribute(
            'original', $original
        );

        unless (exists $controls{$cid}) {

            $source->setAttribute(
                'method', 'unresolved'
            );

            next;
        }

        $source->setAttribute('resolved', $cid);
        $source->setAttribute('method', $method);

        # Deduplicate resolved parent controls.

        next if $resolved{$cid}++;

        # Collect Linux-compatible candidates.

        for my $mapping (
            $controls{$cid}->findnodes('mapping')
        ) {
            my $tid = $mapping->getAttribute(
                'technique-id'
            );

            next unless exists $techniques{$tid};

            $matches{$tid}{$cid} = $mapping;
        }
    }

    my $total = scalar keys %resolved;

    $out->setAttribute(
        'resolved-controls', $total
    );

    # Rank candidates by distinct control overlap.

    my @ranked = sort {
        scalar(keys %{$matches{$b}})
            <=>
        scalar(keys %{$matches{$a}})
            ||
        $a cmp $b
    } keys %matches;

    $out->setAttribute(
        'candidate-count', scalar @ranked
    );

    for my $tid (@ranked) {

        my $count = scalar keys %{$matches{$tid}};
        my $score = $count / $total;

        my $candidate = $out->addNewChild(
            undef, 'candidate'
        );

        $candidate->setAttribute('id', $tid);
        $candidate->setAttribute('matches', $count);
        $candidate->setAttribute(
            'score', sprintf('%.4f', $score)
        );

        my $technique = $techniques{$tid};

        $candidate->appendTextChild(
            'name', $technique->findvalue('name')
        );

        $candidate->appendTextChild(
            'url', $technique->findvalue('url')
        );

        $candidate->appendTextChild(
    'description',
    $technique->findvalue('description')
);

$candidate->appendTextChild(
    'version',
    $technique->findvalue('version')
);

$candidate->appendTextChild(
    'modified',
    $technique->findvalue('modified')
);

for my $platform (
    $technique->findnodes('platform')
) {
    $candidate->appendTextChild(
        'platform', $platform->textContent
    );
}

        for my $tactic (
            $technique->findnodes('tactic')
        ) {
            $candidate->appendTextChild(
                'tactic', $tactic->textContent
            );
        }

        # Preserve the individual CTID relationships.

        for my $cid (
            sort keys %{$matches{$tid}}
        ) {
            my $source = $candidate->addNewChild(
                undef, 'mapping-source'
            );

            $source->setAttribute(
                'control', $cid
            );

            $source->setAttribute(
                'relationship-id',
                $matches{$tid}{$cid}->getAttribute(
                    'relationship-id'
                )
            );
        }
    }

    $rule_count++;
    $candidate_count += scalar @ranked;

    printf "%s: %d controls, %d candidates\n",
        $rid, $total, scalar @ranked;
}

for my $rid (@requested_rules) {
    warn "Requested rule not found: $rid\n"
        unless $processed{$rid};
}

$root->setAttribute('rule-count', $rule_count);

$doc->toFile($output, 1);

printf "\nProcessed rules: %d\n", $rule_count;
printf "Candidate associations: %d\n", $candidate_count;

print "Generated $output\n";
