# Product Brief

> This document captures the **product and project context** for development teams.
> It ensures all agents understand the product's purpose, users, constraints, **and the project's foundation**.

## Project Foundation

The engineering-facing "what is this repository."

- **Project Name**: [Repository / project name]
- **Objectives**: [Primary engineering objectives and success criteria for the project]
- **Scope**: [What this project does and explicitly does not cover]
- **Repository Structure**: [Top-level layout — apps/, packages/, services/, etc. and what each holds]
- **Key Stakeholders**: [Teams/owners responsible for this codebase]

## Product Overview

- **Name**: [Product name]
- **Value Proposition**: [What problem it solves and for whom]
- **Product Type**: [SaaS/CLI/Library/Platform/API/Mobile App/etc.]
- **Stage**: [Concept/MVP/Beta/GA/Mature]

## Key Functionality

Core capabilities this product provides:

- [Core capability 1]
- [Core capability 2]
- [Core capability 3]

## Markets Serviced

- **Primary Market**: [Industry/vertical - e.g., Healthcare, Finance, E-commerce]
- **Secondary Markets**: [Other industries if applicable]
- **Geographic Focus**: [Regions/countries if applicable, or "Global"]
- **Market Size**: [If known - TAM/SAM/SOM estimates]

## Competitive Landscape

- **Direct Competitors**: [List main competitors]
- **Indirect Competitors**: [Alternative solutions users might choose]
- **Key Differentiators**: [What sets this product apart]
- **Competitive Advantages**: [Unique strengths - technology, UX, pricing, etc.]

## Key Personas

### Primary Users

| Persona | Role | Goals | Pain Points | Success Metrics |
|---------|------|-------|-------------|-----------------|
| [Name] | [Job title/role] | [What they want to achieve] | [Current challenges] | [How they measure success] |

### Secondary Users

| Persona | Role | Goals |
|---------|------|-------|
| [Name] | [Job title/role] | [What they want to achieve] |

### Administrators/Operators

| Persona | Role | Responsibilities |
|---------|------|------------------|
| [Name] | [Job title/role] | [What they manage/configure] |

## User Flows

- **Primary Flow**: [Main happy path - what most users do most often]
- **Onboarding**: [How new users get started]
- **Key Workflows**:
  - [Critical user journey 1]
  - [Critical user journey 2]

## Success Metrics & KPIs

### Business Metrics
- [Revenue, ARR, MRR targets]
- [Conversion rates]
- [Customer retention/churn]

### Product Metrics
- [DAU/MAU targets]
- [Engagement metrics]
- [Feature adoption rates]

### Technical Metrics
- [Uptime targets]
- [Latency targets]
- [Error rate thresholds]

## Non-Functional Requirements

<!--
  To assess a group: set `**Assessed**: yes`, uncomment its fields, replace the
  exemplars with real values, and delete any field with no requirement.
  Agents read this file as ambient context and none of them reads an NFR group
  by name, so an unfilled `[SLA, e.g., 99.9%]` reads as a decision — which is
  why the exemplars stay commented until someone has actually decided.
  Unfilled state: `bash scripts/placeholder-scan.sh .sparkle/product.md`.
-->

### Performance

**Assessed**: no

<!--
- **Response Time**: [Target latency, e.g., p95 < 200ms, p99 < 500ms]
- **Throughput**: [Expected load, e.g., 1000 req/s]
- **Concurrent Users**: [Expected simultaneous users]
- **Page Load Time**: [If web app - e.g., < 3s on 3G]
-->

### Scalability

**Assessed**: no

<!--
- **Users**: [Current and projected user count]
- **Data Volume**: [Current and projected data size]
- **Growth Rate**: [Expected growth trajectory]
- **Peak Load**: [Expected peak vs average ratio]
-->

### Security

**Assessed**: no

<!--
- **Authentication**: [Method - OAuth 2.0, SAML, API keys, MFA, etc.]
- **Authorization**: [Model - RBAC, ABAC, ACL, etc.]
- **Compliance**: [Standards - SOC2, HIPAA, GDPR, PCI-DSS, FedRAMP, etc.]
- **Data Classification**: [Sensitivity levels handled - Public, Internal, Confidential, Restricted]
- **Encryption**: [At rest, in transit requirements]
-->

### Availability & Reliability

**Assessed**: no

<!--
- **Uptime Target**: [SLA, e.g., 99.9%, 99.99%]
- **Recovery Time Objective (RTO)**: [Max acceptable downtime]
- **Recovery Point Objective (RPO)**: [Max acceptable data loss]
- **Disaster Recovery**: [DR strategy - active-active, active-passive, etc.]
- **Backup Strategy**: [Backup frequency and retention]
-->

### Data & Privacy

**Assessed**: no

<!--
- **Data Residency**: [Where data must be stored - regions/countries]
- **Data Retention**: [How long data is kept, deletion policies]
- **Privacy Requirements**: [GDPR, CCPA, LGPD, etc.]
- **PII Handling**: [How personal data is collected, stored, processed]
- **Data Portability**: [Export requirements]
- **Right to Deletion**: [Data deletion process]
-->

### Accessibility

**Assessed**: no

<!--
- **Target Compliance**: [WCAG level - A, AA, AAA]
- **Key Requirements**:
  - [ ] Screen reader compatibility
  - [ ] Keyboard navigation
  - [ ] Color contrast compliance
  - [ ] Focus indicators
  - [ ] Alt text for images
  - [ ] Captions for video/audio
-->

### Internationalization (i18n)

**Assessed**: no

<!--
- **Supported Languages**: [List of languages]
- **Localization Needs**:
  - [ ] Currency formatting
  - [ ] Date/time formatting
  - [ ] Number formatting
  - [ ] RTL support
  - [ ] Cultural considerations
-->

### Browser/Platform Support

**Assessed**: no

<!--
- **Browsers**: [Chrome, Firefox, Safari, Edge - versions]
- **Mobile**: [iOS, Android - versions]
- **Desktop**: [Windows, macOS, Linux - if applicable]
-->

<!-- END NFR GROUPS -->

## Integration Points

### External Systems

| System | Purpose | Protocol | Direction |
|--------|---------|----------|-----------|
| [System name] | [Why integrated] | [REST/GraphQL/gRPC/etc.] | [Inbound/Outbound/Both] |

### APIs Consumed

| API | Provider | Purpose |
|-----|----------|---------|
| [API name] | [Provider] | [What it's used for] |

### APIs Provided

| API | Purpose | Consumers |
|-----|---------|-----------|
| [API name] | [What it does] | [Who uses it] |

### Data Sources

| Source | Type | Frequency |
|--------|------|-----------|
| [Source name] | [Database/API/File/Stream] | [Real-time/Batch/etc.] |

## Constraints & Assumptions

### Business Constraints

- [Budget limitations]
- [Timeline requirements]
- [Resource constraints]
- [Organizational constraints]

### Technical Constraints

- [Platform requirements]
- [Browser/device support]
- [Legacy system compatibility]
- [Technology restrictions]

### Assumptions

- [Key assumption 1]
- [Key assumption 2]
- [Key assumption 3]

## Risks

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| [Risk description] | [High/Medium/Low] | [High/Medium/Low] | [Mitigation strategy] |

## Open Questions

- [ ] [Question needing resolution]
- [ ] [Question needing resolution]

## Document History

| Date | Author | Changes |
|------|--------|---------|
| [Date] | [Agent/Person] | Initial creation |

## Last Refreshed

[Date of last Sparkle refresh]
