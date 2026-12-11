---
title: "Context-aware Assessment of Linux Hardening"
subtitle: "Enriching OpenSCAP Reports with Security and Functional Impact"
author: "Christopher Wiggins"
affiliation: "School of Computing and Informatics, University of Louisiana at Lafayette"
location: "Lafayette, Louisiana, USA"
email: "christopher.wiggins1@louisiana.edu"
date: "2026-12-03"
bibliography: references.bib
toc: false
numbersections: true
documentclass: IEEEtran
classoption: conference

abstract: |
    Modern security compliance scanning software like OpenSCAP identify
    benchmark failures but provide limited context for understanding
    their security implications or operational effects. In this paper,
    we propose a prototype method for enriching OpenSCAP reports with
    rule explanations, configuration evidence, security context, and
    observed functionality outcomes. The proposed prototype combines
    XCCDF results with phase-specific assessment data and curated rule
    context, and checks the assessment metadata with the corresponding
    scan. ATT&CK context is resolved through NIST SP 800-53 control
    references and CTID mapping data; separately reviewed rule-specific
    associations are displayed with their rationale and limitations. A
    controlled SSH hardening case illustrates the report across pre- and
    post-remediation phases. Separate access tests found that direct
    root SSH was denied after the change while user account
    administration through sudo remained available. This bounded
    evaluation demonstrates the reporting approach’s feasibility; it
    does not establish general exploitability, mitigation effectiveness,
    or administrator usability. These experiments illustrate how scan
    results paired with configuration and service evidence can help
    administrators assess both hardening outcomes and operational
    tradeoffs. This bounded evaluation demonstrates the reporting
    approach’s feasibility; it does not establish general
    exploitability, mitigation effectiveness, or administrator
    usability.
---

# Introduction

Effective security hardening of servers and the systems they run is a
critical aspect of a System Administrator's job. The most widely used
solutions automate the scanning, detection and remediation of security
vulnerabilities. Current security compliance scanning identifies
compliance failures but provide limited context for understanding the
security implications of the failure or operational effects of the
remediation. The Security Content Automation Protocol (SCAP), developed
by the National Institute of Standards and Technology (NIST), was
created to facilitate this solution, and is an attempt to provide a
standard that could be used by different products to automate security
compliance scanning and hardening [@nist-scap13].

OpenSCAP assesses a system's security compliance against established
baselines and scans for known software vulnerabilities. It provides
administrators with detailed pass/fail reports, vulnerability lists, and
automated remediation scripts in formats such as bash scripts or
Ansible yaml playbooks. XCCDF is used for checking system settings such
as password policies, file permissions, firewall rules, and kernel
parameters—against standardized security profiles like CIS Benchmarks,
DISA STIG, PCI-DSS, or HIPAA. OVAL is used to inspect installed packages
and software versions against vulnerability databases like Red Hat
Security Advisories or CVEs to identify security flaws.

OpenSCAP evaluates security configuration using SCAP content and can
produce reports from the resulting assessments [@openscap-manual].
ComplianceAsCode supplies machine-readable security policies, including
content implementing CIS guidance. These capabilities provide the
foundation for this project; the proposed enrichment supplements the
existing report rather than replacing its checks or remediation
information.

One of the weaknesses of the current implementation of OpenSCAP is that
the reports generated can be difficult to read and use by the user. The
current reports provide information about identified deviations from
security baselines, but do not provide additional relevant context
around why the rules were considered compliant/noncompliant (what
preconditions led to this), what effect the proposed system change would
have on a system and it's services, whether an improvement leads to a
meaningful reduction in attack surface, and leaves the decision making
to the user who may need to perform additional research on their own.

## Proposed Solution

The proposed solution provided in this project is a system for an
"Enhanced Report" generation added to OpenSCAP that separates reusable
knowledge about a control from observations about a specific host and
from the conclusions drawn using those observations. Its intended output
is a report in which each substantive assessment can be traced to a
mapping revision, a selected scan result, and supporting evidence. The
initial implementation appends the curated context to native OpenSCAP
HTML. The planned extension will regenerate host-specific
interpretations after a new scan and evidence refresh. The report
assessment is meant to be "dynamic", or that the report's interpretation
can change when given different before-and-after evidence. To put more
simply; the central Idea is to preserve the scanner's result, then add
carefully linked evidence that helps an administrator interpret what
changed and decide whether it fits their operational needs.

The project does not assume that existing tools lack contextual
explanations, nor does it claim that this approach is novel across
literature. A comparative related-work review remains necessary before
making that claim. Improved administrator comprehension is a motivation,
not a measured outcome of the present laboratory study.

## Contributions

The primary contributions of this project include an assessment method,
a prototype implementation of the solution, and a demonstration of the
prototype in a lab environment. The evidence-based assessment method
separates curated explanations, observations from a particular scan and
test run, and the conclusions drawn from them. This helps prevent a
failed check from being treated as proof of a successful attack, or a
passing check as proof that every access path is safe. The prototype
adds context to OpenSCAP reports. The assessment builder and XSLT
renderer preserve OpenSCAP's original result while adding specific
evidence, related-rule context, and a qualified interpretation. Part of
the contribution is it's handling of conflicting, missing or mismatched
evidence: the report can leave an assessment "indeterminate" instead of
presenting unsupported certainty. Lastly, the SSH experiment tested
direct-root login, showed "success" before the change and was denied
afterward, and the tested named login and sudo workflow still worked.
The earlier permissions regression and correction show why related
controls can matter to the interpretation as well.

# Technical Background

## OpenSCAP

OpenSCAP is an open source implementation of the National Institute of
Standards and Technology (NIST)'s Security Content Automation Protocol
(SCAP), developed by Red Hat. The OpenSCAP ecosystem provides multiple
tools that allow administrators to assess, measure, and enforce security
controls. It is a software for evaluating security configuration and
vulnerability content expressed through SCAP specifications. SCAP is a
family of specifications; XCCDF provides a structured format for
checklists, benchmarks, rules, and assessment results
[@nist-scap13]. OpenSCAP can evaluate a SCAP datastream against a
chosen profile and produce machine-readable results and an HTML report.
Depending on content, checks may use OVAL or another supported check
engine [@openscap-manual]. OpenSCAP can generate remediation scripts
from the resulting XCCDF content, in the form of a bash script or an
Ansible yaml playbook.

## XCCDF and it's use by OpenSCAP

XCCDF is "A structured collection of security configuration rules for
some set of target systems."[@nist-xccdf12]. It is an XML format for
expressing security checklists and benchmarks. It is designed to support
generating documentation for tailoring based on organization and
situation and automate compliance testing through scoring. The
specification defines a data model and format for storing results of
checklists and other guides, and therefore facilitates a more common use
of better security practices [@nist-xccdf12].

example 1.1: an XCCDF result records a rule identifier and its result. The
real document has more srtucture, this shows the part that will be
transformed:

```xslt
<xccdf:TestResult
 xmlns:xccdf=
 "http://checklists.nist.gov/xccdf/1.2">

 <xccdf:rule-result
  idref="xccdf_org.ssgproject
  .content_rule_sshd_disable_root_login">
   <xccdf:result>fail</xccdf:result>
  </xccdf:rule-result>
</xccdf:TestResult>
```

XCCDF defines the structure for benchmarks and their results. OpenSCAP
evaluates the selected content and can produce XCCDF results and an HTML
report.

A benchmark can contain rules and profiles, and XCCDF also defines how
assessment results are represented. A profile selects which rules are in
scope for a particular assessment. XCCDF describes and organizes this
assessment, but does not, by itself, inspect the server.

A simplified relationship looks like the following:
    - Benchmark: the collection of guidance and checks.
    - Profile: a specific requirement, suck as disabling direct SSH root
      login.
    - Rule: a specific requirement, such as disabling direct SSH root
      login.
    - Check: the test used to evaluate that requirement.
    - Test Result: the recorded outcome for each rule, such as `pass` or
      `fail`

Rule results have specific meaning. In the OpenSCAP manual, a "pass"
means the target satisfied the rule's conditions, and "fail" means it
did not. `notselected` means the rule was outside the chosen profile,
while `notapplicable` concerns whether the content applies to the
target, so these should not be treated as interchangeable. Scan
results are narrower than a security verdict. From the result
definitions, it follows that a failed check establishes
nonconformance with a rule's conditions, but by itself, it does not
prove an attacker can exploit the system. Likewise, a passing check
does not prove the entire system is secure [@openscap-manual].

OpenSCAP is the evaluator. For example, in the lab, it receives the
Ubuntu SCAP content and the CIS Level 1 Server profile, evaluates the
selected checks against the VM, and records results. The content is
packaged as a SCAP source data stream, which may bundle the XCCDF
benchmark with check definitions and platform applicability information.
OpenSCAP can save "machine-readable" results and generate an HTML report
from those results [@openscap-manual].

## Overview of XSLT

XSLT is a language for transforming XML documents, and the technology
used for OpenSCAP's XCCDF stylesheets. A stylesheet contains templates
that match parts of an input document. "XPath" expressions select
elements or values from the XML and the templates use them to build an
output document, for example, the resulting HTML report [@w3c-xslt10].


```xslt
<xsl:stylesheet version="1.0"
 xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
 xmlns:x="http://checklists.nist.gov/xccdf/1.2"
 exclude-result-prefixes="x">

 <xsl:output method="html"
 encoding="UTF-8" indent="yes"/>

 <xsl:template match="/">
  <html>
   <head>
    <title>Assessment results</title>
     </head>
     <body>
      <h1>Assessment results</h1>

      <xsl:apply-templates select=
      "//x:rule-result"/>
     </body>
  </html>
</xsl:template>

  <xsl:template match="x:rule-result">
    <div class="rule">
      <h2>
        <xsl:value-of select="@idref"/>
      </h2>

      <p>
        Result:
        <xsl:value-of select="x:result"/>
      </p>

      <xsl:choose>
        <xsl:when test="x:result = 'pass'">
          <p>The rule passed its check.</p>
        </xsl:when>
        <xsl:when test="x:result = 'fail'">
          <p>The system did not meet
          this rule's conditions.</p>
        </xsl:when>
        <xsl:otherwise>
          <p>Review the recorded
          result for this rule.</p>
        </xsl:otherwise>
      </xsl:choose>
    </div>
  </xsl:template>

</xsl:stylesheet>
```

In the forked build of OpenSCAP, the original report stylesheet handles
the standard report sructure. The added stylesheet modules can use the
results and matching context or assesssment data to render an additional
HTML. For example, a template can find the `sshd_disable_root_login`
result (used in the first experiment), look up its project-authored
explanation, and display the relevant access-test evidence beside it.

The stylesheet presents and relates data. In the provided experiments,
OpenSCAP supplies scan results, the experiment supplies observed behavior,
and the XSLT renders them together while retaining the original OpenSCAP
verdict. The prototype assessment builder supplies the interpretation,
and the XSLT displays it.

## Existing Limitations

OpenSCAP can provide more detail than a pass/fail label. It's HTML
reports can contain detailed check information. For OVAL-based checks,
the manual says full OVAL results files are generated when
`--oval-results` is requested [@openscap-manual].

The evaluation of the experiment does not measure usability or broad
effectiveness of. The project demonstrates a prototype and selected
cases, it can not claim that administrators make better decisions or
that the report improves security overall until user study or broader
comparative evaluation is conducted.

## Research Question and Scope

Can a report generated by OpenSCAP, enriched with evidence provide a
"phase-specific", traceable assessment of controls while preserving
the original result? To what extent can OpenSCAP compliance reports be
extended with contextual assessments that explain configuration
findings, remediation effects, and their implications for system
functionality and attack surface? Does the prototype associate results
and behavior evidence with the correct rule, host, or phase and flag
missing or mismatched evidence?

The problem addressed here is how to present that relationship
consistently and traceably. A failed configuration check identifies a
departure from the evaluated policy, but a useful explanation of its
security relevance needs the conditions under which a particular access
or attack route is possible, as well as the configuration of surrounding
services. A passing result likewise needs an interpretation: it
establishes the outcome of that check, not universal protection against
an adversary technique. Operational consequences must be evaluated
alongside the configuration change when a service or administrative
workflow is required.

To provide more clear evaluation in the SSH demonstration, I will provide
what changed for the tested root access path, and how the required named
account's availability was effected.

The experiment is a bounded prototype evaluation, not a general test of
OpenSCAP or CIS hardening. The boundaries defined for the experiment are
as follows:

- Environment: Ubuntu Server 24.04 in a Proxmox VM.
- Assessment context: ComplianceAsCode 0.1.82
- Validated implementations: report features/rules assessment logic
  supports
- Experiments: Nov 17 ssh and Nov 4-5 permissions regression/follow as
  separate cases. ID nginx and cron observations as supporting work
- Meaning of "dynamic":  as stated before, we will define dynamic as the
  report's ability to change interpretation when given different
  evidence.

The study does not evaluate other operating systems or profiles, every
CIS control, all services or attack paths, quantitative risk, or
administrator comprehension.

# Related Work

## SCAP Assessment and Reporting

OpenSCAP provides the assessment and reporting foundation for this
project. Its command-line tool evaluates SCAP content against a selected
XCCDF profile and can save the results as an ARF record. It can also
generate a human-readable HTML report during the scan or later from
saved XCCDF or ARF results. When the content includes remediation data,
OpenSCAP can generate scripts or Ansible playbooks for selected rules
[@openscap-manual].

This project builds on the workflow by extending report generation while
preserving the native OpenSCAP result. It adds curated rule context and
an assessment based on separately collected configuration, access-test,
and administrative-function evidence. The extension therefore adds an
evidence-linked interpretation alongside the scan result; it does not
replace the scanner’s evaluation.

## Context in Configuration-Assessment Tools

Configuration-assessment tools often provide explanatory material
alongside a compliance result. CIS-CAT Pro’s HTML report can include a
recommendation’s description, rationale, remediation, references, the
collected state of the target, and the expected conditions for passing.
Its “Impact” field describes adverse consequences that may occur when a
recommendation is implemented [@cis-cat-html-report].

Wazuh’s Security Configuration Assessment (SCA) also supports
contextualized checks. Its check definitions can include a description,
rationale, remediation, and compliance mappings, including MITRE ATT&CK
mappings in the documented example. Wazuh reports check states such as
passed, failed, and not applicable; for a check that cannot be
evaluated, it can provide a reason [@wazuh-sca-how-it-works].

Rule explanations, remediation guidance, impact descriptions, and
framework mappings are already established features of assessment tools,
shown in these examples . The distinction in this project is its use of
separately collected, host-specific behavioral evidence alongside the
scan result: for example, testing whether the SSH access path was denied
and whether the required administrative workflow remained available
after the change. This is a comparison of the documented capabilities
relevant to the project, not a comprehensive evaluation of either
product.

## Testing Hardening Guidance

Scapolite addresses the quality and maintenance of
security-configuration guides. Its authors describe guides that store
machine-readable implementation and validation information, with
automated pipelines that generate implementation and checking artifacts
and test them on system images. They emphasize this testing because
errors in hardening instructions or checks can affect both security and
system functionality [@stockle2022scapolite].

Scapolite is related to this project through its emphasis on validating
hardening guidance and its effects. The focus differs: Scapolite’s
pipeline tests the implementation and validation artifacts are generated
from a guide, while this project extends the report workflow to
interpret scan results alongside separately collected evidence of system
behavior. This is a comparison of emphasis, not a claim that Scapolite
cannot produce contextual reports.

# Experimental Methodology

In summary, the methodology is a paired, evidence-based before-and-after
evaluation. For example, I changed one selected control setting, like
`ssh`, measured its effect on both a defined access path and a required
administrative workflow, then observed whether the report presents those
observations correctly. The main demonstration is one prepared SSH test
pair, not a broad penetration test or study.

## Test environment

The experiment used Ubuntu Server 24.04 KVM/QEMU Virtual Machines in
Proxmox. For the main SSH demonstration, I recorded OpenSCAP version
1.3.9, ComplianceAsCode content 0.1.82, and the CIS level 1 profile. The
machines reused an IP address, so the IP was not treated as proof of VM
identity, instead, the hostname, VM selection, snapshot notes, and scan
metadata established which target the evidence came from.

| Item                  | Recorded details                                                                                                                                                                                                                                                                   |
|---                    |---                                                                                                                                                                                                                                                                                 |
| Target                | Ubuntu Server 24.04.5 LTS; kernel `6.8.0-147-generic` was recorded on baseline VM `scap-b`.                                                                                                                                                                                        |
| Scanner and content   | OpenSCAP 1.3.9; ComplianceAsCode content 0.1.82; CIS Ubuntu 24.04 Level 1 Server profile (`xccdf_org.ssgproject.content _profile_cis_level1_server`).                                                                                                                              |
| Attacker              | Parrot Security 7.4 workstation used for the SSH tests.                                                                                                                                                                                                                            |
| VM state              | Primary run: Proxmox VM 100, `scap-exp01`, with snapshot `exp01-pre` recorded. The baseline notes identify VM 200, `scap-b`, snapshot `b00-clean-os`.                                                                                                                              |
| Target identification | For the primary run, clones shared the `cis-test` account and IP `10.10.20.136`, so IP alone was insufficient. The run was identified using hostname `scap-exp01`, VM/snapshot notes, and scan metadata. Older notes record `10.10.20.198`; keep that address tied to its own run. |
| VM/network specs      | Baseline VM `scap-b`: 2 vCPU, 4 GB RAM, 64 GB disk.                                                                                                                                                                                                                                |
: Laboratory Environment {.float}

## Prepared Baseline

The SSH baseline was prepared to test a specific scenario, or whether
someone with an already authorized root public key could log in
directly. The key was added before the experiment, so this was not an
"untouched default installation" and did not test credential theft.

Before the intervention, I recorded:
- The effective SSH settings, including `PermitRootLogin without-password`
- The OpenSCAP result for the root-login rule
- A controlled direct-root SSH attempt.
- a separate login as "cis-test" user followed by sudo
- scan metadata and timestamps

## First applied intervention

The first intervention applied to the experiment VM was an addition of
a root-owned (file mode 0600) SSH configuration drop-in setting:
`PermitRootLogin no`. SSH configuration was then validated and the
service was reloaded. The evidence recorded the effective setting and
service state. The Authorized-keys file hash was unchanged across the
intervention, which supports the claim that the key material was not
changed as part of the hardening step.

## Repeated measurements

After the intervention, I repeated the same two tests:
- The direct root SSH test reached SSH, offered the recorded workstation
  key, and ended in "permission denied", exit status 255
- The named account login followed by sudo still succeeded, returning
  the expected non-root and root identities with exit status 0.

A rescan with the same recorded datastream digest showed the root-login
rule changed from `fail` to `pass`, and the drop-in permissions rule
passed in both phases. The profile scan still exited with status 2
because other rules such as the selected cipher, key-exchanged, and MAC
checks remained `failed`. The exit status therefore does not mean the
root-login experiment failed.

# System Design and Implementation

## Architecture and Data Flow

The prototype extends the OpenSCAP report-rendering path while retaining
the scanner’s original XCCDF results. The report receives the XCCDF
results and separate XML inputs for curated rule guidance,
phase-specific assessment data, ATT&CK context, ATT&CK technique
details, and reviewed rule-specific associations. Curated guidance is
selected using the benchmark identifier, content version, and rule
identifier. ATT&CK entries are associated with the XCCDF rule and
include control-reference resolution and candidate techniques derived
through NIST SP 800-53 Rev. 4 mappings. Separately reviewed associations
can add rule-specific rationale and limitations, with technique
descriptions supplied by the ATT&CK catalog.

At render time, the XSLT templates combine these inputs with the
selected scan phase to produce the HTML report. The assessment template
checks that its phase and metadata match the XCCDF result before
presenting a narrative; missing or inconsistent input produces an
indeterminate assessment. The ATT&CK context stays explanatory:
candidate associations do not prove exploitability or mitigation, and
the same mapping may appear in both pre- and post-change reports even as
the evidence-based assessment changes.

![Overall Architecture of the proposed OpenSCAP report-enrichment
prototype.](img/overall-prototype-architecture.png)

The system uses three kinds of input, each with a different role:

- Scan Data: OpenSCAP's XCCDF results, including the selected rule
  results, profile, target and TestResult identity. The original report
  is generated from the same scan data.
- Run Evidence: for each phase, records such as effective SSH settings,
  root-login and administrator-login transcripts, exit statuses,
  timestamps, intervention output, and content digests.
- Curated context: Reusable, project-authored information keyed to
  benchmark ID, content version, and rule ID. It can contain the rule
  explanation, threat releationship and its conditions, references,
  limitations, and guidance.

In the fresh SSH package, `tools/build_assessment.py` uses python and
`lxml` to read the phase evidence and produce `reports/assessment.xml`.
It processes pre and post evidence independently, checks that there
is a single intended scan result and unique results for the selected SSH
rules, then records the information such as the target, profile,
timestamp, status, captured settings, etc. It also classifies the
root-login test from the transcript, rather than exit code:

- A successful login requires exit status zero, root identity output,
  and the expected hostname.
- A denial requires exit status 255 plus evidence that the connection
  reached SSH, the key was offered, and the final result was "permission
  denied" without root identity output.
- Conflicting evidence is flagged rather than forced into a success or
  denial category.

This distinguish also prevents a timeout or connection refusal from
being misreported as proof that authentication was blocked.

The XSLT renderer takes the native scan result and uses the assessment
and context data to add information to the HTML report. It preserves the
OpenSCAP verdict while adding the project's assessment, functional test
outcome, conditional guidance, and links to supporting evidence. The
renderer then checks whether the assessment matches the report's
information. If key metadata or evidence doesn't match, the displayed
assessment can be indeterminate. A related rule, such as the drop-in
permissions check, is read from the same scan; an absent or nonbinary
result isn't silently treated as a pass.

The report links to evidence in the package and includes hashes. Those
hashes identify the bytes used to build the report, they do not
independently prove who captured them or that all capture conditions
were authentic.

## "Dynamic" Reporting

The starting point was the HTML report generated from an OpenSCAP XCCDF
result file. The file presented benchmark rules, the scan's pass/fail
outcomes, and the associated check details. The report provided an
authoritative record of the evaluated scan, but lacked proper details
and context that would help an administrator understand the
preconditions of the configuration that led to the result, why each
control matters, and what evidence might verify operation.

I established earlier that the prototype is capable of generating
reports "dynamically". "Dynamic" in this context is referring to the
ability of the report generator to update the interpretation of the scan
results based on changes in the results or observations. It is not
referring to "live monitoring" of the system, or an "automated" test of
any one rule or rescanning of the VM. For example, the "pre" report can
show the root-login rule failing alongside a successful controlled root
login, and the "post" report can show the rule passing and the
root-login test begin denied, while the named-account administrative
test remains successful.

## Enrichment

The first extension added curated rule context to the report. An
external context document maps a rule to relevant context using the
benchmark identifier and version, along with the rule identifier. The
enrichment stylesheet reads the document and renders a contextual
section alongside the corresponding rule in the HTML report.

Depending on the rule, the section can include a review status, an
explanation or guidance, source references, and ATT&CK reference,
verification guidance, and known limitations. For example, it can tell
the user what a rule is intended to protect and point to relevant
documentation containing more information. The benchmark and rule
matching makes the mapping specific to the content being scanned rather
than relying only on a rule name or broad topic.

This stage enriches the interpretation of the OpenSCAP result, but it
does not change the scan or determine whether the target is compliant.
The added context is curated reference material, not a new observation
about the host. The report therefore keeps the scan result distinct from
the explanatory material. The report displays the ATT&CK reference and its
review status from the curated context entry.That status describes the
mapping's review state, not the host's compliance result.

The template matches context using the benchmark ID, version, and rule
ID, then renders the review status and curated guidance.

```xslt
<xsl:variable name="entry"
  select="$map/e:benchmark[
    @id=$benchmark/@id and @version=$benchmark/
    cdf:version]/e:rule[@id=$item/@id]"/>

<xsl:when test="$entry">
  <p><strong>Review status: </strong>
    <xsl:value-of select="$entry/@review-status"/>
  </p>
  <xsl:for-each select="$entry/e:guidance">
    <h5><xsl:value-of select="@heading"/></h5>
    <p><xsl:value-of select="e:text"/></p>
  </xsl:for-each>
</xsl:when>
```

## Evidence-based Assessment

The next extension added an assessment tied to the experiment's scan
phases, such as pre-remediation, post-remediation, and follow-up. A
separate assessment document contains phase-specific metadata and
observations. The report stylesheet receives that document and a phase
selection, then associates the evidence with the relevant rule result.

The assessment section explains the reason for the evaluated result,
identifies the rule and phase, and presents the configuration or
operational evidence captured for that phase. It can also summarize
security effect and functional verification, provide decision or
remediation guidance, and list supporting evidence and documentation.
For example, in EXP-01, the report can show the effective
`PermitRootLogin` value alongside the rule's scan result and the
access-test evidence for that phase.

The assessment layer adds a rule-level explanation to the native XCCDF
result. For each report phase, the renderer receives the scan result and
a separate assessment XML document. Before using the assessment data, it
checks that the phase, TestResult identifier, scan timestamps, target,
profile, and selected rule result match the XCCDF input. If required
data is missing or those values conflict, the report presents the
assessment as indeterminate rather than attaching uncertain evidence to
the finding. These checks help prevent phase or scan mix-ups; they do
not independently authenticate how the evidence was collected.

```xslt
<xsl:when test="
  $p/consistency/@status!='consistent'
  or not($p/consistency/@status)
  or (($setting/value='no') != ($result='pass'))
">
  The cause is indeterminate because the scan and
  configuration evidence require reconciliation.
</xsl:when>
<xsl:when test="$result='pass'">
  The captured setting meets this requirement and
  supports the PASS result.
</xsl:when>
<xsl:otherwise>
  The captured setting differs from the
  required value and supports
  the FAIL result.
</xsl:otherwise>
```

A key design decision was to avoid presenting mismatched or incomplete
inputs as a confident conclusion. The assessment checks that its phase
and rule information correspond to the selected scan, including metadata
such as the target, profile, timestamps, and result status. If required
information is missing, duplicated, or inconsistent, the report
identifies the assessment as indeterminate. Where the experiment did not
capture a detail, the report says so instead of inferring it from a
pass/fail result.

For the SSH root-login rule, the report uses the captured effective
PermitRootLogin setting to explain how the configuration relates to the
scan result. It reports related controls, such as SSH drop-in file
permissions, as separate context rather than folding them into the
root-login verdict. The report then summarizes the finding, its security
relevance, and possible remediation, with supporting references and
evidence. The native OpenSCAP result remains visible alongside this
added explanation.

The SSH access tests and the named-account-and-sudo checks are
experimental evidence for interpreting the change’s observed effects.
Keep them distinct from the scanner’s compliance result. In particular,
don’t say the current renderer independently ran or verified those tests
unless its assessment input actually parses their records. The
assessment is bounded decision support: it does not by itself prove
exploitability, attack prevention, or preservation of untested
functionality.

| Report iteration  | Added content                                                                                                                                                                                   | Contribution                                                                                                                                           |
|---                |---                                                                                                                                                                                              |---                                                                                                                                                     |
| Default OpenSCAP  | XCCDF rule results and check details in the generated HTML report.                                                                                                                              | Preserves the scan’s findings, but leaves their broader security and operational meaning to the reader.                                                |
| Enriched report   | Curated rule context matched by benchmark, version, and rule ID: explanations, review status, references, and relevant limitations or verification guidance.                                    | Places guidance beside the finding without changing the underlying OpenSCAP result.                                                                    |
| Assessment report | Phase-specific experiment evidence linked to the scan: reason for the result, observed configuration, security or functional observations where captured summary, and supporting documentation. | Shows how the finding relates to the tested system state before or after remediation. Missing or inconsistent evidence is identified as indeterminate. |

: Progress from Default Report to Enriched Assessment Report {.float}

## Mitre ATT&CK Integration

The prototype also associates selected benchmark rules with curated
MITRE ATT\&CK context. The association is supplied as enrichment
metadata and matched to a rule using the benchmark identifier, content
version, and rule identifier. OpenSCAP does not generate this mapping,
and the report presents it as explanatory context rather than as a
scanner finding or evidence that an attack occurred.

For the SSH example, the root-login control is associated with ATT\&CK
technique T1078.003, Valid Accounts: Local Accounts. This is an
author-curated relationship: the experiment tests whether a party with
an already authorized root key can obtain a direct root session. Before
the change, the test succeeds; afterward, it is denied. The report's
assessment can therefore describe the observed change in that access
path while retaining the ATT\&CK context in both reports.

The mapping does not mean that disabling direct root SSH eliminates
abuse of valid local accounts. ATT\&CK's technique covers a broader set
of behaviors, and this experiment tests only the specified SSH path. The
mapping is not an official CIS-to-ATT\&CK mapping, an attack detection,
or a measure of risk reduction. Cite the ATT\&CK technique source where
you introduce the mapping.

For sshd_disable_root_login experiment, the enrichment metadata
associates the rule with MITRE ATT&CK technique T1078.003, Valid
Accounts: Local Accounts [@mitre-t1078-003]. This association is curated
context; it is not a mapping produced by OpenSCAP. In the prepared
baseline, the effective SSH setting was PermitRootLogin
without-password, and the test workstation obtained a root session using
its authorized key. After the intervention set PermitRootLogin no,
OpenSCAP reported the rule as passing, the root SSH attempt was denied,
and named-account login followed by sudo remained available. The report
therefore describes the tested direct-root SSH path as blocked after the
change. It retains the ATT&CK reference in both reports because the
technique covers broader behavior than this one path.

| Report input                             | Before                         | After                                                           |
|---                                       |---                             |---                                                              |
| OpenSCAP rule `sshd_disable _root_login` | Fail                           | Pass                                                            |
| Effective `PermitRootLogin`              | `without-password`             | `no`                                                            |
| Root SSH test                            | Successful root session        | Authentication denied                                           |
| Named-account login and sudo             | Verified                       | Verified                                                        |
| ATT&CK context                           | T1078.003, curated association | Same association; interpretation reflects the new test evidence |
:Curated ATT&CK context {.float}

### Data Ingestion and Preprocessing

The integration of MITRE ATT&CK into the reporting prototype required a
mechanism for acquiring, extracting, and organizing adversarial
technique information in a format compatible with the existing XSLT
reporting architecture. The Enterprise ATT&CK dataset is distributed in
Structured Threat Information Expression (STIX) JSON format, containing
technique definitions, relationships, and other security-related objects
[@mitreattack_stix_data]. Although this representation is suitable for
exchanging threat intelligence, directly processing the complete dataset
during report generation would introduce unnecessary complexity and
computational overhead.

A preprocessing mechanism was therefore implemented in Perl using the
`JSON::PP` and `XML::LibXML` libraries. The first preprocessing script,
`build-catalog.pl`, extracts attack-pattern objects from the Enterprise
ATT&CK dataset and excludes revoked and deprecated techniques. Relevant
attributes, including technique identifiers, STIX identifiers, names,
descriptions, tactics, supported platforms, and documentation URLs, are
extracted and organized into a structured XML catalog. This catalog
provides a centralized representation of active ATT&CK techniques that
can be queried directly through XPath expressions during report
generation.

Since the evaluated XCCDF content does not provide direct ATT&CK
technique references, an intermediate mapping mechanism was required.
The Center for Threat-Informed Defense (CTID) mapping dataset for NIST
SP 800-53 Revision 4 was selected to establish indirect associations
between XCCDF rules and ATT&CK techniques [@citd_nist_mapping_methodology].

A second preprocessing script, `build-mappings.pl`, extracts security
control definitions and mitigation relationships from the CTID dataset.
Because the mapping dataset corresponds to ATT&CK version 12.1, while
the technique catalog was generated from version 20.1, historical
technique identities must be reconciled against the newer dataset. Each
historical association is evaluated against the active technique catalog
using both the external ATT&CK technique identifier and the underlying
STIX identifier. Associations that cannot be resolved to active
techniques are excluded.

The resulting control-mapping XML document preserves the NIST control
identifiers, associated ATT&CK technique identifiers, and original
relationship identifiers. Retaining this information provides
traceability between automatically derived associations and their
underlying mapping sources.

By separating dataset preprocessing from report generation, the
prototype avoids repeatedly processing the original STIX datasets. The
generated XML catalogs can be reused across multiple compliance
assessments and regenerated independently when updated datasets become
available. This approach also maintains compatibility with the existing
XML-based reporting architecture without requiring modifications to the
OpenSCAP scanning engine.

### XML Normalization

The initial implementation of the automated rule-resolution mechanism
generated a self-contained XML document in which each rule-specific
candidate association included ATT&CK technique metadata. Although this
simplified the retrieval of contextual information during report
generation, it introduced considerable redundancy. Individual ATT&CK
techniques frequently appeared as candidates for multiple XCCDF rules,
resulting in repeated storage of identical technique information
throughout the generated document.

To address this limitation, the XML architecture was normalized by
separating technique metadata from rule-specific association data. Under
the revised architecture, the ATT&CK catalog serves as the authoritative
source of technique information, while the rule-context XML document
stores technique identifiers, resolved control references,
control-overlap scores, and mapping provenance.

During report generation, the XSLT stylesheet retrieves a candidate's
technique identifier from the rule-context document and uses it to
locate the corresponding technique definition within the ATT&CK catalog.
Technique names, descriptions, and documentation references are
therefore resolved dynamically rather than duplicated within each
rule-specific association.

This separation also accommodates manually reviewed technique
associations without requiring a separate copy of the underlying
technique metadata. Reviewed associations retain only the technique
identifier, rule-specific rationale, and relevant limitations, while
descriptive information is retrieved from the shared catalog.

The normalized architecture reduces data redundancy and separates
externally maintained technique information from locally generated
contextual associations. It also improves maintainability by providing a
single location for technique metadata and allowing the individual
components of the preprocessing and reporting pipeline to be updated
independently, subject to version compatibility.

The effects of this architectural refinement on storage requirements and
observed rule-resolution execution time are examined in the Evaluation
and Results section.

![XML Normalization Performance](img/xml-norm.png)

The ATT&CK extension prepares and joins three kinds of data: OpenSCAP
rule references, ATT&CK technique data, and control-to-technique
mappings. The technique catalog is built from MITRE’s Enterprise ATT&CK
STIX 2.1 data and retains identifiers, names, tactics, descriptions,
links, and release information for report generation.

For each XCCDF rule, the resolution process reads its NIST SP 800-53
references. Where necessary, it resolves a reference through its parent
control, then uses the available CTID NIST-to-ATT&CK mappings to
identify candidate techniques. The generated rule context retains the
control-resolution method and the controls supporting each candidate.
This uses published control mappings as a bridge; it does not mean that
ATT&CK techniques are inferred from the host’s scan results. CTID
describes its mappings as a way to relate controls to ATT&CK techniques,
while cautioning that a mapping alone does not measure control
effectiveness.

The report stylesheet joins this context to the matching XCCDF rule and
the local ATT&CK catalog. It displays automatically derived candidates
separately from reviewed, rule-specific associations, including their
rationale and limitations. In the SSH example, the report shows reviewed
association T1021.004 [@mitre_t1021_004]. The association adds threat context to the
finding; it does not establish that the technique is exploitable on the
assessed host or that the control prevents it. The OpenSCAP result
remains the scan result, and the association’s review status describes
the mapping’s review state.

## Integration and Rule-Specific Handling

The report extensions are integrated into OpenSCAP's existing HTML
rendering path. The report implementation stylesheet
`xccdf-report-imple.xsl` includes the enrichment and assessment
stylesheets. Within the existing rule-detail panel, it calls the
evidence-assessment template and then the security-context template,
passing the current rule and, for assessment, the current XCCDF test
rule status. This places the new material alongside the original check
details while preserving OpenSCAP's existing result and report
structure.

The two additions use separate inputs and serve different purposes. The
enrichment template reads a curated context document through the
`enrichment-file` parameter. It matches entries against the current
benchmark ID and version and rule ID, then renders material such as the
review status, explanation, references, and limitations. If no mapping
exists, it displays a message that context is unavailable. This lookup
is rule-specific, but its rendering logic is shared across rules.

The assessment template reads experiment data through `assessment-uri`
and selects a scan phase through `assessment-phase`. It associates the
assessment entry with the current rule and XCCDF test result. Before
presenting an explanation, it checks that the selected phase and rule
are unique and that key metadata such as the test-result ID, target,
profile, etc. matches the report. When the inputs cannot be matched
reliably, it reports the assessment as indeterminate.

Assessment content is specialized for the experiments rather than
generated from a universal rule interpretation. In the SSH experiment,
the template checks the captured effective `PermitRootLogin` setting
against the scan result. It also displays related SSH drop-in
permission results and any supplied root-login and administrator-access
test evidence. If per-file permissions were not captured, the report
says that those details are unavailable instead of inferring them from
the rule status.

For EXP-03, the assessment template dispatches the
`file_permissions_cron_d` rule to a separate cron-specific template.
That template checks the assessment metadata against the scan's
benchmark, version, phase, target, profile, timestamp, and rule result.
It then renders the recorded directory mode, observed security effect,
functional verification, related rule results, decision guidance, and
evidence references. The report also qualifies those observations: for
example, a heartbeat or service check provides evidence about that
tested function, but does not prove that every scheduled job behaved
correctly.

![Summarizes how ATT&CK context is resolved and incorporated into the report.](img/attack-context-resolution.png)

## Testing reporting logic

The reporting logic was tested with eight automated tests in
tools/test_assessment.py. The tests used the saved EXP-01 pre/post
evidence to check the expected SSH access classifications, plus negative
cases for missing evidence, transport failure, a wrong hostname, absent
sudo evidence, and conflicting log output. The tests also checked that
the rendered report showed the expected assessment and evidence links,
and that mismatched report metadata produced an indeterminate
assessment.

The tests passed in development and were rerun on the workstation,
where the output reported
`Ran 8 tests ... OK.`.

![Enhanced narrative report output](img/shot1.png)

![continued](img/shot2.png)

## Implementation and Validation Limitations

The main limitation of the prototype is that the report adds
interpretation to selected OpenSCAP results, but it does not make the
underlying scan "more comprehensive", which is a qualitative and
subjective measurement and those additions depend on their own data
sources and rules.

Enrichment requires a context entry that matches the benchmark ID,
version, and rule ID. That specificity helps avoid attaching guidance to
the wrong version of a rule, but it also means the report only has
enriched context for rules that have been mapped. If the benchmark
version or rule ID changes, the mapping may stop matching until it is
reviewed and updated. The template can report that no context matches,
but it currently does not automatically discover or write new guidance.

The context itself is maintained material. Explanations, ATT&CK
references, verification advice, and limitations may become outdated or
may not cover every environment. A reference to an ATT&CK technique
describes a relationship considered relevant to the control
[@mitre-t1078-003] ; it does not demonstrate that the tested host is
vulnerable to that technique or that an attack succeeded. Similarly, a
control’s association with a vulnerability or threat does not establish
that the host has a particular CVE.

The assessment logic contains cases for the rules and experiments
implemented so far, including SSH settings and the cron directory
permission experiment. These cases can connect a rule result to details
that matter for that experiment, such as an effective SSH setting or a
recorded directory mode. They do not provide a universal explanation for
every XCCDF rule.

Adding another control may require more than adding text to the report.
The experiment must capture suitable evidence, represent it in the
assessment input, and have template logic that interprets it
appropriately. Without those pieces, the report can show the original
OpenSCAP result and check details, but it cannot produce the same
tailored assessment.

A result is only as informative as the evidence captured for its phase.
For example, the SSH assessment can relate `PermitRootLogin` to the scan
result and display the access tests that were recorded. A service or
heartbeat check in the cron experiment supports a statement about that
tested behavior; it does not show that every scheduled task ran
correctly or that all workloads were unaffected.

Evidence is also time- and environment-specific. A scan and a
configuration capture made at different times may reflect different
system states. The templates check selected metadata to ensure that
phase and scan inputs correspond, and they can report an assessment as
indeterminate when required information is missing or inconsistent.
Those checks reduce the chance of presenting mismatched evidence as a
confident explanation; they cannot guarantee that every observation is
complete or that no system state changed between measurements.

The report can state that an observed setting agrees with a rule’s
requirement and supports the reported result. That is narrower than
proving that the setting alone caused the result in every circumstance.
Other configuration sources, conditional settings, timing, or check
behavior may matter. Likewise, a passing result indicates that the
evaluated check passed under the scan conditions; it is not proof that
the host is secure. A failing result identifies a configuration finding,
but does not by itself prove exploitability or quantify the likelihood
or impact of an attack.

For that reason, the assessment includes uncertainty language and points
readers to the original check details and evidence. When the evidence
does not establish a cause, the report should say that rather than infer
one.

The XSLT templates transform scan and assessment data into HTML. They do
not change the target system, execute the compliance checks, or alter
OpenSCAP’s XCCDF results. The added assessment is therefore a separate
interpretation layer. If the assessment input or its generation process
is wrong, the HTML can present incorrect supplemental material even
though the underlying scan result remains unchanged.

This also creates a maintenance dependency: the XSLT templates,
assessment-data format, benchmark content, and report-generation process
must remain compatible. Changes to the XCCDF structure or rule
identifiers may require updates to the lookup and rule-specific
templates.

The experiments show that the system can generate reports that combine
OpenSCAP outcomes with selected context and captured evidence for the
tested controls. Unless a user study or a broader technical evaluation
is conducted , they do not establish that the reports improve
administrator comprehension, reduce remediation errors, or generalize to
arbitrary benchmarks and systems.

The evaluation therefore demonstrates report generation for the selected
experiments, rather than general coverage or improved administrator
decision-making.

# Evaluation and Results

The evaluation has two parts, and the results of each are kept separate.
The experiment was testing whether the reporting software handles
evidence as intended, and showing what the report can say about a
hardening change using selected system controls.

## Prototype evaluation

The assessment builder and renderer were evaluated for the following:

- It preserves OpenSCAP's original rule result
- It associates evidence with the correct phase, target, profile,
  TestResult, and rule
- It distinguishes a real SSH authentication denial from a connection
  faliure
- It can handle missing or conflicting evidence without presenting an
  unsupported conclusion
- It can render the assessment and supporting evidence links

The package's tests cover recorded pre/post outcomes, missing evidence,
transport failure, and mismatched scan metadata.

## First system experiment: Fresh SSH run

The first experiment I performed, for the purposes of this paper will be
called "EXP-01", examined whether disabling direct SSH login for root
changed the relevant OpenSCAP result and blocked that tested access path
while preserving normal administration through the user cis-test.

There was an initial experiment run on November 4th, and a cleaner
follow-up demonstration on November 17th, which will be kept separate.
The first exposed a permissions regression, while the later demonstrated
the access change with the drop-in permissions correct from the start.

The prepared baseline, named "scap-exp01, Proxmox ID 100", was based on
a snapshot named "exp01-pre", and a clone of the control running Ubuntu
24.04.5 LTS with Linux kernel 6.8.0-147-generic. The scans used OpenSCAP
1.3.9 and ComplianceAsCode Security Guide 0.1.82 and `CIS Ubuntu 24.04
LTS Level 1 Server` profile [@complianceascode-ubuntu2404].

The main control was `sshd_disable_root_login`. Before the change, the
effective SSH configuration included:

- `PermitRootLogin without-password`
- `PubkeyAuthentication yes`
- `PasswordAuthentication yes`

The `without-password` configuration allowed root to authenticate with a
public key. For the experiment, an authorized public key for root was
deliberately installed to be able to measure the effect of the
configuration, i.e. if that known access path was denied or allowed.
A key for `cis-test` user was also tested using `sudo ssh`. The
pre-scan reported `sshd_disable_root_login: fail`, which was the
expected result.

The intervention added a root-owned, mode 0600 SSH drop-in setting
`PermitRootLogin no`. The recorded procedure validated and reloaded SSH
with `sshd -T` and reported `permitrootlogin no`. The file hash of the
authorized key remained unchanged across the intervention,
distinguishing the configuration change from a change to the file. The
result supports the following: the tested root SSH route changed from
successful to denied while the tested account administrative workflow
remained available. The post root ssh attempt returned exit-code 255,
while `cis-test` user sudo ssh test succeeded with exit 0 and returned
the root identity. The post-scan reported `root-login` rule as a pass,
which was the expected result. It does not establish that every
administrative task or service remained functional. Other SSH
cipher, key-exchange, and MAC checks remained `failed`, which is why
the profile scan still exited 2.

The experiment revealed an unintended side effect: the new drop-in was
mode 0644, so the related `file_permissions_sshd_drop_in_config` rule
changed from pass to fail. The affected file was corrected to 0600 and a
targeted follow-up scan passed the rule for both the root-login and drop-in
permissions. This was a separate, targeted follow-up, not another
full-profile scan.

The original full scans both returned exit code 2. The aggregate counts
in the HTML stayed at 229 pass, 114 fail, and 65 "not applicable", even
though two individual rules moved in opposite directions. (Totals alone
concealed the root-login improvement and the permissions regression)

The later November 17th experiment used the same `PermitRootLogin`
change, but created the drop-in as 00-exp01-demo.conf with mode 0600 and
root ownership, effectively preventing the earlier unexpected
permissions error. The recorded pre-post datastream was identical.

Before the intervention, the controlled root SSH test succeeded with
exit code 0 and returned UID 0. After the intervention, the verbose SSH
log supported authentication denial, and the test returned exit code
255. The `cis-test` login followed by sudo ssh succeeded both before and
after, with exit code 0.

- `sshd_disable_root_login:` fail-> pass
- `file_permissions_sshd_drop_in_config:` pass -> pass
- Full-profile scan exit 2 before and after

Other SSH checks, including cipher, key-exchange, and MAC findings,
remained failed. These controls are outside of the scope of the
experiment.

```sh
evidence and information will be displayed here
```

| Measurement                       | Before intervention   | After intervention              |
|---                                |---                    |---                              |
| Effective `PermitRootLogin`       | `without-password`    | `no`                            |
| `sshd_disable_root _login`        | Fail                  | Pass                            |
| Drop-in permissions rule          | Pass                  | Pass                            |
| Controlled direct-root SSH        | Root identity; exit 0 | Authentication denied; exit 255 |
| `cis-test` login followed by sudo | Succeeded; exit 0     | Succeeded; exit 0               |
| Full-profile scan exit            | 2                     | 2                               |

: EXP-01 Results {.float}

## Supporting Observations

The November 17th experiment showed us that the change in
`PermitRootLogin` from `without-password` to `no` changed the selected
OpenSCAP rule from fail to pass. The captured test and log showed that
the direct-root SSH path succeeded before the intervention and was
denied afterword, showing a meaningful change in both compliance and
security for the selected control. The tested user path for `cis-test`
also remained available. Additionally, the November 4th experiment
separately showed why related rules matter: the root-login result
improved while the new drop-in's permissions regressed, then both
selected rules passed after a correction.


## Interpretation of SSH Results

Overall, as this was a controlled access-path test, this is not proof
that changes prevent all attacks on root or demonstrates credential
theft or exploitation. The results support a conditional recommendation
to keep the root login restriction where user account administration
meets the host's requirements, and separately review automation that
relies on direct root SSH.


## Second System Experiment: Nginx Service Availability and Exposure

The second experiment, named `EXP-02`, was intended to examine two
related but different CIS checks: whether nginx is installed, and
whether its service is enabled or running. The point was to distinguish
software presence from service operation, while checking what disabling
nginx does to a legitimate web request.

The baseline machine was cloned from the same control as the EXP-01. The
second experiment had nginx 1.24.0 installed from the default ubuntu
repository, and created a test page at /var/www/html/exp02.txt  with the
expected text "exp02-baseline-v1". Before the intervention, a request
returned HTTP 200 and the page checksum was recorded.

The nginx experiment seeks to separates three states that are easy to
conflate:

1. *Package installed*: nginx files are present.
2. *Service Enabled*: systemd is configured to start nginx automatically.
3. *Service active and reachable*: nginx is running and the test client
   can reach the web page.

The benchmark rules address separate parts of the whole:
`package_nginx_removed` checks package presence, while
`service_nginx_disabled` concerns the service. Both belong to the
benchmark's "web server services are not in use" control
[@complianceascode-ubuntu2404].

The baseline scan reported both rules as failing:

- `package_nginx_removed:` nginx was installed.
- `service_nginx_disabled`: nginx was enabled and running.

These findings identify configuration states and do no establish the
possibility of an attacker exploiting nginx. The HTTP check adds evidence
that the test page was being served from the test client's position.

The recorded intervention was to disable nginx with `systemctl disable
nginx`. The service was later confirmed inactive and disabled. The
package remained installed, so this condition tested service
disablement, not package removal. The CIS content's suggested remediation
for the service rule uses `systemctl mask --now nginx.service`.

The pre-intervention test included an HTTP request to test the nginx
service, which resulted in an HTTP 200 response.


| Condition                          | Package Rule     | Service Rule                                  | Functional Check                           |
|---                                 |---               |---                                            |---                                         |
| nginx serving test page            | fail             | fail                                          | HTTP 200 with expected content             |
| service disabled, package retained | expected to fail | expected to pass if requred state was reached | repeat same HTTP request and record result |
| package removed                    | expected to pass | exptected to pass if service is absent        | repeat same request, record response       |

:test {.float}

The complete paired scan and post-intervention HTTP record still need to
be assembled, so the above will be treated as an observation, not a
claim for a measured HTTP failure or scan pass.

## System experiment 3: cron directory permissions

The third experiment, named "EXP-03" is a permissions change to
/etc/cron.d, followed by a check that a scheduled heartbeat job ran. It
ran on a cloned VM similar to the former experiments with changes only
to cron. The baseline /etc/cron.d was recorded as mode 0755, owned by
root:root. The experiment changed the directory to 0700, which leaves
the owner and root with read, write and execute permissions, while group
and other users lose access to list or traverse. A user named
'exp03-probe' was created to test listing and reading the heartbeat job
before and after the change.

After the permission change, the cron restart returned exit code 0 and
the service was reported active. The heartbeat log contains entries at
one-minute intervals through 21:54:01 UTC; the log was read at 21:54:25
UTC. This supports the conclusion that the measured heartbeat continued
during the observed period, including after the cron restart. It doesn't
prove that other scheduled jobs on the system continued to work or that
the permission change is safe for every cron workload.

The targeted rule `file_permissions_cron_d` from the OpenSCAP scan
changed from fail before the intervention to pass in the first post-scan
and the repeat post-scan. The scan exit codes were 2 before and 0 for
both post-scans. Each result file contains 648 entries: one evaluated
rule and 647 marked `notselected`.

Evidence also showed that the exp03-user could list and read the
heartbeat job before the change, but not after. Appending to the job
with `cat '' >> /etc/cron.d/file` was denied both before and after.
Administrator reading succeeded and the heartbeat continued both before
and after cron restarted successfully.

The change restricts group and other users from reading or traversing
/etc/cron.d, but mode 0755 from before intervention already denied them
write access. Therefore, the change does not by itself demonstrate that
an unprivileged user was prevented from modifying cron jobs; the
recorded modes indicate that they lacked that write permission
beforehand.

After tightening access to the cron configuration directory, the
observed scheduled task kept running through the test window.

### Evaluation of XML Normalization

The original and normalized XML architectures were evaluated by
executing the automated rule-resolution mechanism against the complete
Ubuntu 24.04 LTS security content datastream, containing 648 distinct
XCCDF rules. Both implementations generated a total of 60,122 candidate
associations.

The original implementation produced approximately 116 MiB of
rule-context XML data, whereas the normalized implementation reduced
this requirement to approximately 15 MiB, representing an estimated
reduction of 87.1%. The observed execution time also decreased from
12.111 seconds to 3.006 seconds, representing a reduction of
approximately 75.2%.

These results suggest that separating technique metadata from
rule-specific associations reduces both storage requirements and the
computational overhead associated with generating redundant XML
elements. Furthermore, subsequent report-generation tests confirmed that
technique names and documentation URLs remained available through
dynamic catalog lookups.

Although both implementations generated an identical number of candidate
associations, complete identifier-level equivalence was not
independently established. Additionally, the recorded execution times
represent individual observations rather than repeated measurements
under controlled benchmarking conditions. The results should therefore
be interpreted as evidence of an architectural improvement within the
evaluated environment rather than a generalized performance guarantee.

# Discussion

## Interpretation of the SSH Findings

In the November 17th EXP-01 experiment, the `PermitRootLogin no`
restriction coincided with a change from successful direct root SSH to
denied authentication for the tested key, while named-account SSH login
followed by sudo remained successful. This supports the conclusion that
the measured direct-root access path was restricted without disrupting
the tested administrative workflow. It does not establish that all
routes to privileged access were blocked or that other workloads would
remain functional.

A conservative interpretation is that the experiment verifies the
expected effect of one SSH configuration change under a controlled test,
rather than measuring a general reduction in compromise risk. The tested
root credential could no longer obtain a direct root session, but the
named account retained sudo access; the experiment therefore restricted
one access path without eliminating the tested route to administrative
privilege. The single before-and-after pair and operator-recorded target
identity also limit causal and general claims. The findings support the
report’s ability to connect a rule result with observed configuration
and behavior, but they do not establish that this restriction would
prevent a real intrusion or preserve every operational workflow.

## Related Control context

The earlier EXP-01 run illustrates the value and limits of
related-control context. The root-login rule passed after remediation,
while the SSH drop-in permissions rule failed because the file was
recorded with mode 0644; a later permission correction produced a
passing result. This shows that a report can expose a separate
configuration issue alongside the primary finding. However, the
observed mode granted read access but not group or other write
access, and the experiment did not demonstrate unauthorized
modification or an access outcome caused by the permissions. The
finding should therefore be presented as a benchmark failure
requiring review, not as evidence that the root-login remediation
was bypassed. In the newer demonstration, the permissions rule
passed in both phases, so the historical regression should not be
attributed to that run.

## Implications for evidence-linked reporting

Evidence-linked reporting makes the basis of an assessment more
inspectable by connecting a rule result with the configuration and
behavioral observations used to interpret it. In the SSH demonstration,
this allows the reader to distinguish the scanner’s root-login result
from the observed direct-login test and the separate
administrative-function test. The links and hashes support traceability
within the supplied evidence package, but they do not independently
authenticate the source or collection conditions of that evidence. The
assessment also remains bounded by the prototype’s input format and
selected tests. Thus, evidence linkage improves the report’s capacity to
show how its interpretation was formed; it does not establish the
completeness, authenticity, or general applicability of the underlying
observations.

## Limitations

This evaluation is limited in scale and scope. The primary automated
demonstration is one prepared before-and-after SSH pair on Ubuntu Server
24.04, using a selected root public-key path and a named-account login
followed by sudo as the measured administrative workflow. An earlier SSH
run provides supplementary evidence about a permissions-rule failure and
correction, but its access-test record is not sufficiently comparable to
serve as an equivalent replication. The findings therefore describe the
observed laboratory conditions and should not be generalized to other
systems, credentials, workloads, or administrative practices.

Evidence association and interpretation also rely on operator-supplied
records. The prototype checks selected metadata and consistency
conditions, but it does not independently authenticate VM identity,
snapshot lineage, credential identity, or evidence-collection time. The
baseline root-login record does not independently establish the key
fingerprint, and global sshd -T output may not represent settings
applied by connection-specific Match blocks. The parser handles the
documented transcript format rather than arbitrary SSH logs, while the
assessment does not reconstruct every OpenSCAP or OVAL evaluation path.

Finally, the evaluation does not measure real-world attack likelihood or
prevention, preservation of all required functionality, or administrator
decision quality. The eight software tests exercise selected
implementation cases; they are not independent security trials or a user
study. Automated assessment is demonstrated for two SSH controls, while
other reported experiments remain outside that validated implementation.
The threat explanation is project-curated and has not received
independent review. Accordingly, the results support feasibility of the
evidence-linked reporting approach within this bounded case, not general
effectiveness or improved operational outcomes.

# Conclusion and Future Work

This project examined whether an enriched OpenSCAP report could explain
selected configuration findings and update its assessment when evidence
about access paths, related controls, and required functionality
changes. The prototype demonstrated the feasibility of the solution
within the evaluated SSH scenario. In the November 17th experiment
EXP-01, the tested root SSH path changed from successful to denied after
root restriction, while account login followed by sudo remained
available. The earlier run also showed why an assessment should retain
related context: a permissions result can change independently of the
primary root login result.

These results support a bounded conclusion. A report that combines the
native scan result with saved configuration and behavior evidence can
describe the measured security and functionality changes more
specifically than a pass/fail transition alone. The evaluation does not
establish that all attack paths were prevented, that other workloads
would remain functional, or that administrators make better decisions
with the enriched report. It uses a small and intentionally seleted
implementation behavior rather than security outcomes. The project
therefore demonstrates a reporting approach and laboratory method, not a
general measure of risk or proof that remediation is operationally safe
in every environment.

Future work should first complete and document reproduction of the
reporting implementation from a clean checkout, including the integrated
source revision and visual verification of the generated reports and
evidence links. The SSH demonstration should then be repeated using
explicitly identified snapshots and consistent evidence collection, so
that scan results, effective configuration, and behavioral tests can be
attributed to each condition with greater confidence.

The method can next be evaluated with additional scenarios, including
the reported nginx and cron observations. Each scenario should define
its security and functionality measurements before intervention, and
should distinguish a whole-profile comparison from a test designed to
isolate one control. Evidence handling should also be extended to detect
stale, conflicting, or incorrectly associated records, and to capture
connection-specific configuration where relevant.

Broader rule coverage will require further curated explanations and
independent review of the threat relationships, prerequisites, and
limitations. Finally, determining whether the enriched reports improve
administrator understanding or decisions requires a comparative user
evaluation. Until such a study is conducted, the prototype should be
described as evidence-linked decision support, without claiming measured
improvements in administrator outcomes.

# Appendix

# Appendix A. Experimental Environment and Evidence

## A.1 Test environment

Experiments were conducted on Ubuntu Server 24.04 virtual machines
managed with Proxmox VE. The target system reported Ubuntu 24.04.5 LTS
and kernel 6.8.0-147. Scans used OpenSCAP 1.3.9 with ComplianceAsCode
content 0.1.82, the `ssg-ubuntu2404-ds.xml` data stream, and the CIS
Ubuntu 24.04 Level 1 Server profile
(`xccdf_org.ssgproject.content_profile_cis_
level1_server`). Parrot
Security 7.4 was used as the external test workstation for the SSH
experiment.

Proxmox snapshots provided rollback points between experiment phases.
The lab also used cloned virtual machines that shared the `cis-test`
account and private IP address. Consequently, IP address alone was not
treated as proof of target identity; run notes, hostname output, VM and
snapshot selection, and scan metadata were used together. These
snapshots and clones supported controlled state changes but do not
constitute independent experimental trials.

## A.2 Experiment observations

| Experiment and phase| Configuration or scan evidence|Functional evidence|
|---       |---                                                                                                                                                                                                                                                                               |---                                                                                                                                                                                                                        |
| EXP-01 historical, pre          | sshd_disable _root_login: fail; file_permissions _sshd_drop_in_config: pass                                                                                                                                                                                                      | Historical access-test records are insufficient to establish comparable pre/post authentication outcomes.                                                                                                                 |
| EXP-01 historical, initial post | Root-login rule: pass; drop-in permissions rule: fail                                                                                                                                                                                                                            | The new SSH drop-in was recorded as mode `0644`.                                                                                                                                                                          |
| EXP-01 historical, follow-up    | Root-login rule: pass; drop-in permissions rule: pass                                                                                                                                                                                                                            | The drop-in permission was corrected to `0600`.                                                                                                                                                                           |
| EXP-01 demonstration, pre       | Effective `PermitRootLogin without-password`; root-login rule: fail; drop-in permissions rule: pass                                                                                                                                                                              | Controlled root SSH succeeded with exit status 0. Named-account login and `sudo` succeeded.                                                                                                                               |
| EXP-01 demonstration, post      | Effective `PermitRootLogin no`; root-login rule: pass; drop-in permissions rule: pass                                                                                                                                                                                            | Controlled root SSH was denied with exit status 255. Named-account login and `sudo` still succeeded. The full-profile scan exited 2 in both phases; selected strong-cipher, key-exchange, and MAC checks remained failed. |
| EXP-02 nginx                    | Nginx packages remained installed. After `systemctl disable nginx`, the service was observed inactive and no Nginx listener was observed. **Insert exact saved pre/post scan results for `package_nginx_removed` and `service_nginx_disabled` after checking the result files.** | Before the intervention, the test page returned HTTP 200 with body `exp02-baseline-v1`.                                                                                                                                   |
| EXP-03 cron directory           | `/etc/cron.d` changed from mode `0755` to `0700`; the recorded heartbeat-file hash was unchanged. **Insert the exact cron-directory rule result from the saved OpenSCAP results.**                                                                                               | Cron restart returned 0, the service remained active, and heartbeat entries continued at roughly one-minute intervals through 21:54 UTC.                                                                                  |

: Experiments and their Evidence {.float}

The EXP-01 demonstration used
`/etc/ssh/sshd_config.d/00-exp01-demo.conf`, owned by root with mode
`0600`, containing `PermitRootLogin no`. The intervention record reports
that SSH configuration was validated and the service reloaded.

## A.3 Evidence and reproduction index

The experiment evidence archive contains the phase-specific scan
results, effective SSH settings, root-login and named-account test
output, intervention record, and generated reports. The EXP-01
assessment package includes:

- `evidence/pre/results.xml` and `evidence/post/results.xml`
- `evidence/pre/sshd-effective.txt` and `evidence/post/sshd-effective.txt`
- Each phase’s root-login and administrator-login logs and exit-status files
- `evidence/intervention.log` and `evidence/post/drop-in-permissions.txt`
- `reports/assessment.xml`, `reports/pre-assessed.html`, and `reports/post-assessed.html`

From the extracted EXP-01 package, the report and software checks can be
reproduced with:

```sh
python3 tools/build_assessment.py \
 evidence reports --xsl xsl/xccdf-report.xsl

python3 tools/test_assessment.py
```

# References
