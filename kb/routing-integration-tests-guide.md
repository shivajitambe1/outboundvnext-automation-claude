# Routing-NG Integration Tests Guide

## Overview

This guide provides detailed information about the routing-ng-integration-tests framework - service-level integration tests that validate the complete routing pipeline for NICE CXone.

**Repository**: `repos/routing-ng-integration-tests/`

## Purpose

**Integration testing for routing services** - validates the entire routing pipeline works correctly from end-to-end at the service layer.

**What this tests**:
- Routing pipeline components (Distributor, FindMatch, Blender, State Aggregator, Match Distributor)
- Service-to-service interactions
- Kafka message processing
- Routing rules, skills, proficiency, attributes
- Database state validation
- API endpoint behavior

**What this does NOT test**:
- UI interactions (use Automation-VNext for UI testing)
- End-user workflows through the browser

## Tech Stack

- **Language**: Java 17
- **Test Framework**: Serenity BDD + Cucumber (BDD approach)
- **Build Tool**: Gradle with Kotlin DSL
- **Key Dependencies**:
  - Serenity BDD for test orchestration and reporting
  - Cucumber for BDD (Gherkin syntax)
  - Kafka Streams for messaging tests
  - JOOQ for database interactions
  - Protobuf/Avro for schema serialization
  - HikariCP for connection pooling
  - Lombok for boilerplate reduction

## Repository Structure

```
routing-ng-integration-tests/
├── build.gradle.kts          # Gradle build configuration
├── settings.gradle.kts       # Gradle settings
├── serenity.properties       # Serenity test configuration
├── CLAUDE.md                 # Repository documentation
├── src/
│   ├── main/java/com/nice/
│   │   ├── serializers/      # Kinesis/Kafka serializers/deserializers
│   │   ├── generators/       # Test data generators (IDs, skills, attributes)
│   │   └── objects/          # DTOs and domain objects
│   │       ├── dtos/         # API request/response models
│   │       ├── Agent.java
│   │       ├── Contact.java
│   │       ├── Match.java
│   │       └── Skill.java
│   └── test/
│       ├── java/com/nice/
│       │   ├── AbstractTestBase.java        # Base class for all tests
│       │   ├── CommonStepDefinition.java    # Shared Cucumber steps
│       │   ├── *StepDefinition.java         # Feature-specific steps
│       │   ├── TestSuite.java               # Test suite runner
│       │   └── TestConstants.java           # Test constants/config
│       └── resources/features/              # BDD feature files (Gherkin)
│           ├── FindMatchBasicSpecification.feature
│           ├── agentCapacityRules_test.feature
│           ├── blender_test.feature
│           └── ...more feature files
```

## Test Architecture

### BDD Pattern (Behavior-Driven Development)

Tests are written using **Cucumber** with **Gherkin** syntax:

**Feature Files** (`.feature`):
- Written in plain English (Given/When/Then)
- Located in `src/test/resources/features/`
- Each scenario tests a specific routing behavior
- Tagged with JIRA ticket IDs (e.g., `@TEST_AOR-2971`)

**Step Definitions** (`.java`):
- Java code that implements the Gherkin steps
- Located in `src/test/java/com/nice/`
- Maps plain English to test code

**Example**:

```gherkin
Feature: FindMatch Basic Specification

  @TEST_AOR-2971
  Scenario: Agent targeted contacts should be delivered
    Given 1 agent(s) are logged in
    And agent(s) are routable
    When Contact routable is sent with targeted agent
    Then match is published
```

### Test Base Classes

**AbstractTestBase.java**:
- Base class for all step definitions
- Manages shared objects (agents, contacts, matches)
- Provides utility methods
- Handles test cleanup with `@AfterScenario`

**CommonStepDefinition.java**:
- Common Cucumber steps used across features
- Agent login/logout steps
- Making agents routable
- Contact creation steps
- Match validation steps

**Feature-Specific Step Definitions**:
- `AgentCapacityStepDefinition.java` - Agent capacity rules
- `BlenderStepDefinition.java` - Blender service tests
- `DigitalRoutingStepDefinition.java` - Digital channel routing
- `ProficiencyStepDefinition.java` - Proficiency-based routing
- `AttributeStepDefinition.java` - Attribute-based routing

### Domain Objects

Core domain objects in `src/main/java/com/nice/objects/`:
- **Agent** - Represents an agent with skills, channels, state
- **Contact** - Represents a contact with priority, skills, attributes
- **Match** - Represents a routing match between agent and contact
- **Skill** - Represents a skill with proficiency level
- **Tenant** - Represents a test tenant
- **TestEngine** - Core test orchestration engine

## Test Categories

Based on feature files, tests cover:

1. **Basic FindMatch** - Core matching logic
2. **Agent Capacity** - Capacity rules and limits
3. **Blender** - Blending logic and prioritization
4. **Digital Routing** - Digital channel-specific routing
5. **Proficiency Routing** - Skill proficiency matching
6. **Attribute Routing** - Attribute-based routing rules
7. **Queue Details** - Queue management and statistics
8. **Contact Retry** - Retry logic for failed contacts
9. **Out of Order Routing** - Special routing scenarios
10. **Tenant Deactivation** - Tenant lifecycle tests

## Running Tests

### Prerequisites

1. **Java 17** - Required JDK version
2. **Docker** - For Testcontainers (Kafka, PostgreSQL)
3. **CodeArtifact Authentication** - AWS CodeArtifact access
4. **Environment Variables**:
   - `CODEARTIFACT_AUTH_TOKEN` - AWS CodeArtifact token
   - `build_env` - Build environment ID (e.g., 107998)
   - `TARGET_ENVIRONMENT` - Target environment (e.g., dev)
   - `TENANT_GUID_ENV` - Tenant GUID for tests (e.g., U200)

### Setup Environment

```bash
# Source your CodeArtifact credentials
source ~/.codeartifact

# Set required environment variables for test execution
export CODEARTIFACT_AUTH_TOKEN=<your-token>
export build_env=107998
export TARGET_ENVIRONMENT=dev
export TENANT_GUID_ENV=U200
```

**IMPORTANT**: All four environment variables must be set before running tests!

### Build and Run Tests

```bash
# Ensure environment variables are set first
export build_env=107998
export TARGET_ENVIRONMENT=dev
export TENANT_GUID_ENV=U200
export CODEARTIFACT_AUTH_TOKEN=<your-token>

# Build the project
./gradlew build

# Run all integration tests
./gradlew integrationTest

# Run specific test suite
./gradlew test --tests "BasicSpecification"

# Run tests with tag
./gradlew test --tests "*FindMatch*"

# Run single scenario by tag
./gradlew test -Dcucumber.filter.tags="@TEST_AOR-2971"

# Run with environment variables inline (alternative)
build_env=107998 TARGET_ENVIRONMENT=dev TENANT_GUID_ENV=U200 ./gradlew test
```

### Viewing Test Reports

After test execution, Serenity generates HTML reports:

```bash
# Reports are generated at:
# target/site/serenity/index.html

# View reports
open target/site/serenity/index.html
```

## Writing New Tests

**IMPORTANT JIRA WORKFLOW**: When adding automated test cases, you MUST:
1. **Create new JIRA Test case(s)** for each test scenario
2. **Link the Test cases to the original story/ticket**

This ensures proper traceability and test management in JIRA.

### Step 1: Create JIRA Test Cases

Before writing code, create JIRA Test cases:
1. Create new Test issue(s) in JIRA
2. Link them to the original story (e.g., AOR-XXXX)
3. Note the Test case ID(s) - you'll use them as tags in your feature file

### Step 2: Create or Update Feature File

Create a `.feature` file in `src/test/resources/features/`:

```gherkin
Feature: Agent Routing Rules

  @TEST_AOR-XXXX
  Scenario: Agent with multiple skills routes to highest priority contact
    Given 1 agent(s) are logged in with 2 skills
    And contact(s) routable with below initial priorities
      | 1 |
      | 5 |
    When agent(s) are routable
    Then Match is published with contact 2
```

**Note**: The `@TEST_AOR-XXXX` tag should match your JIRA Test case ID.

### Step 3: Implement Step Definitions

If steps don't exist, create them in a step definition class:

```java
package com.nice;

import io.cucumber.java.en.Given;
import io.cucumber.java.en.When;
import io.cucumber.java.en.Then;

public class MyFeatureStepDefinition extends AbstractTestBase {

    @Given("{int} agent\\(s) are logged in with {int} skills")
    public void agentsLoggedInWithSkills(int numAgents, int numSkills) {
        // Implementation
    }

    @Then("Match is published with contact {int}")
    public void matchPublishedWithContact(int contactIndex) {
        // Implementation
    }
}
```

### Step 4: Run and Verify

```bash
# Run your new test
./gradlew test -Dcucumber.filter.tags="@TEST_AOR-XXXX"

# Check the Serenity report
```

### Step 5: Update JIRA Test Case

After successful test execution:
1. Update the JIRA Test case with automation status
2. Link to the PR/commit where the test was added
3. Mark the test as "Automated"

## Common Patterns

### Agent Setup

```java
// Login agent with default settings
Agent agent = new Agent.Builder(tenant.getTenantId()).build();
testEngine.login(agent);

// Login agent with specific skills
List<Skill> skills = SkillsGenerator.generateSkills(2);
Agent agent = new Agent.Builder(tenant.getTenantId())
    .withSkills(skills)
    .build();
testEngine.login(agent);

// Make agents routable
testEngine.makeAgentsRoutable(tenant, agentList);
```

### Contact Creation

```java
// Create contact with priority
Contact contact = new Contact.Builder(tenant.getTenantId())
    .withPriority(5)
    .withSkill(skill)
    .build();
testEngine.sendContactRoutable(contact);

// Create targeted contact
Contact contact = new Contact.Builder(tenant.getTenantId())
    .withTargetedAgent(agentId)
    .build();
```

### Match Validation

```java
// Wait for match and validate
Match match = testEngine.waitForMatch(TIMEOUT_THIRTY_SECONDS);
assertNotNull(match, "Match should be published");
assertEquals(expectedAgentId, match.getAgentId());
assertEquals(expectedContactId, match.getContactId());
```

## Best Practices

### 1. Test Isolation
- Each scenario should be independent
- Clean up resources in `@AfterScenario`
- Don't rely on test execution order

### 2. Use Shared Steps
- Reuse common steps from `CommonStepDefinition`
- Don't duplicate step implementations
- Keep feature files readable

### 3. Meaningful Tags
- Tag scenarios with JIRA ticket IDs
- Use tags for test categorization
- Tag smoke tests for quick validation

### 4. Descriptive Scenarios
- Use clear, descriptive scenario names
- Include the bug/story context in scenario description
- Comment complex scenarios

### 5. Timeouts and Waits
- Use appropriate timeouts (see `TestConstants`)
- Wait for asynchronous operations to complete
- Don't use arbitrary sleeps without reason

### 6. Test Data
- Use test data generators (in `generators/` package)
- Generate unique IDs to avoid conflicts
- Clean up test data after scenarios

## Common Gotchas

### 1. Tests Are Slow
- Integration tests take time (minutes, not seconds)
- Run locally before pushing to CI
- Use tags to run subset of tests during development

### 2. Flaky Tests
- Integration tests can be timing-sensitive
- Add appropriate waits for async operations
- Retry failed tests to confirm actual failure
- Fix flaky tests promptly

### 3. CodeArtifact Authentication
- Token expires after 12 hours
- Refresh before running tests: `source ~/.codeartifact`
- CI/CD handles this automatically

### 4. Docker/Testcontainers
- Requires Docker daemon running
- Testcontainers downloads images on first run
- Clean up containers if tests fail

### 5. Database State
- Tests may leave data in test database
- Ensure proper cleanup in `@AfterScenario`
- Check for data leaks if tests fail repeatedly

### 6. Missing Environment Variables
- Tests will fail if required environment variables are not set
- Required variables: `build_env`, `TARGET_ENVIRONMENT`, `TENANT_GUID_ENV`, `CODEARTIFACT_AUTH_TOKEN`
- Check with: `echo $build_env $TARGET_ENVIRONMENT $TENANT_GUID_ENV`
- Set them before running tests (see Setup Environment section)

## Branch Strategy

**IMPORTANT**: This repo uses `develop` branch, NOT `master`!

```bash
# Always branch from develop
git fetch --all
git checkout develop
git pull origin develop
git checkout -b test/AOR-XXXX-description

# Make changes and commit
git add .
git commit -m "Add tests for AOR-XXXX"

# Merge latest develop before creating PR
git fetch --all
git merge origin/develop

# Push and create PR
git push -u origin test/AOR-XXXX-description
gh pr create --base develop --title "Tests: AOR-XXXX Description"
```

## CI/CD Integration

- Tests run in GitHub Actions on PR
- May also run nightly for full regression
- Serenity reports published as artifacts
- Failed tests block PR merge

## Debugging Failed Tests

### Check Serenity Report
- HTML report shows detailed execution flow
- Screenshots and logs captured
- Step-by-step execution details

### Check Logs
- Logback configuration in `src/test/resources/logback-test.xml`
- Add debug logging to step definitions
- Check Kafka/database logs if needed

### Run Locally
- Reproduce issue locally before investigating
- Use debugger to step through code
- Check test data and state

### Common Failure Causes
1. Timing issues - async operations not complete
2. Test data conflicts - IDs not unique
3. Environment issues - services not available
4. State leakage - previous test didn't clean up

## Additional Resources

- **CLAUDE.md** - Repository-specific documentation (repos/routing-ng-integration-tests/CLAUDE.md)
- **Serenity Documentation** - https://serenity-bdd.info
- **Cucumber Documentation** - https://cucumber.io/docs
- **AOR Team** - Advanced Omnichannel Routing team owns this repo
