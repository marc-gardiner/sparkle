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
- Uptime and latency targets live in `.sparkle/quality.md`, as the `availability-slo` and
  `latency` dimensions, so each number is written once
- [Error rate thresholds]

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
