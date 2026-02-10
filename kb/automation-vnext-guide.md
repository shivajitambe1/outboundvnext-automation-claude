# Automation-VNext Framework Guide

## Overview

This guide provides detailed information about the **Automation-VNext** test framework - the C# .NET-based End-to-End (E2E) testing framework for NICE CXone UI and API testing.

**Repository**: `repos/Automation-VNext/`

**Use this framework for**:
- End-to-End UI testing with Selenium WebDriver
- End-to-End API testing with RestSharp
- Full user journey validation through CXone products
- Cross-product integration testing (MAX, Central, etc.)

## Test Framework Architecture

### Core Libraries

#### SeleniumLibrary
- **Purpose**: UI test automation foundation
- **Location**: `SeleniumLibrary/`
- **Key Components**:
  - `PageObjects/`: Page Object Model classes for UI elements
  - `Workflows/`: Multi-step user workflows
  - `BaseClasses/`: Base test classes and drivers
  - `Commons/`: Shared utilities

**When to use**:
- Creating new UI tests
- Adding page objects for new UI features
- Building reusable workflows

#### ApiLibrary
- **Purpose**: API test automation foundation
- **Location**: `ApiLibrary/`
- **Key Components**:
  - `APIs/`: REST API client classes
  - `Objects/`: Request/response models
  - `Authorization/`: Auth helpers
  - `Utility/`: API testing utilities

**When to use**:
- Creating new API tests
- Adding API clients for new endpoints
- Building data setup via API

#### AutomationUtilities
- **Purpose**: Common test utilities and configuration
- **Location**: `AutomationUtilities/`
- **Key Components**:
  - `BaseClasses/`: BaseApiDriver, BaseUiDriver
  - `Clusters/`: Environment/cluster configuration
  - `Browsers/`: Browser setup and management
  - `Commons/`: Shared test utilities
  - `Tools.cs`: Common test helper methods

**When to use**:
- Managing test environment configuration
- Browser setup and management
- Common test data generation

### Page Object Model (POM) Pattern

**Structure**:
```csharp
public class LoginPage : BasePage
{
    // Element locators (private)
    private By _usernameField = By.Id("username");
    private By _passwordField = By.Id("password");
    private By _loginButton = By.CssSelector("button[type='submit']");

    // Constructor
    public LoginPage(IWebDriver driver) : base(driver) { }

    // Page methods (public behaviors)
    public void EnterUsername(string username)
    {
        WaitForElement(_usernameField).SendKeys(username);
    }

    public void EnterPassword(string password)
    {
        WaitForElement(_passwordField).SendKeys(password);
    }

    public HomePage ClickLogin()
    {
        WaitForElementClickable(_loginButton).Click();
        return new HomePage(Driver);
    }
}
```

**Best Practices**:
- Keep locators private
- Expose behaviors, not elements
- Use explicit waits for elements
- Return new page objects on navigation
- One page object per page/component

### Workflows

**Purpose**: Encapsulate multi-step processes that span multiple pages.

**Example**:
```csharp
public class LoginWorkflow
{
    private IWebDriver _driver;

    public LoginWorkflow(IWebDriver driver)
    {
        _driver = driver;
    }

    public HomePage LoginAsUser(string username, string password)
    {
        var loginPage = new LoginPage(_driver);
        loginPage.NavigateTo();
        loginPage.EnterUsername(username);
        loginPage.EnterPassword(password);
        return loginPage.ClickLogin();
    }
}
```

**When to create workflows**:
- Multi-page processes (login, checkout, etc.)
- Setup/teardown processes
- Common test scenarios

## Test Structure

**IMPORTANT JIRA WORKFLOW**: When adding automated test cases, you MUST:
1. **Create new JIRA Test case(s)** for each test scenario
2. **Link the Test cases to the original story/ticket**

This ensures proper traceability and test management in JIRA.

### Test Class Pattern

```csharp
[TestClass]
public class FeatureNameTests : BaseUiDriver  // or BaseApiDriver
{
    [TestMethod]
    [TestCategory("Smoke")]
    public void FEATURE_SUBFEATURE_TestDescription()
    {
        try
        {
            // Arrange
            // Setup test data and prerequisites

            // Act
            // Perform the action being tested

            // Assert
            // Verify expected results
            Assert.IsTrue(condition, "Descriptive message");
        }
        catch (Exception ex)
        {
            // Log and handle failure
            ErrorObject.RecordError("TestFailure", ex.Message);
            throw;
        }
        finally
        {
            // Cleanup (always runs)
            CleanupTestData();
        }
    }
}
```

### Test Naming Convention

Format: `FEATURE_SUBFEATURE_TESTNAME`

Examples:
- `LOGIN_VALID_CREDENTIALS_SuccessfulLogin`
- `AGENTS_CAPACITY_UpdateMaxCapacity`
- `REPORTS_SCHEDULED_CreateDailyReport`

**JIRA Integration**:
- Include the JIRA Test case ID in test comments or test properties
- Link the test to the JIRA Test case for traceability
- Update JIRA Test case status after test is automated

### Test Categories

Common test categories:
- `[TestCategory("Smoke")]` - Critical path tests
- `[TestCategory("Regression")]` - Full regression suite
- `[TestCategory("Integration")]` - Integration tests
- `[TestCategory("UI")]` - UI tests
- `[TestCategory("API")]` - API tests

## Common Patterns

### Explicit Waits

**Always use explicit waits, never Thread.Sleep()**:

```csharp
// Wait for element to be visible
WebDriverWait wait = new WebDriverWait(driver, TimeSpan.FromSeconds(10));
wait.Until(ExpectedConditions.ElementIsVisible(By.Id("elementId")));

// Wait for element to be clickable
wait.Until(ExpectedConditions.ElementToBeClickable(By.Id("buttonId")));

// Wait for page load
wait.Until(driver => ((IJavaScriptExecutor)driver)
    .ExecuteScript("return document.readyState").Equals("complete"));
```

### Error Handling

```csharp
try
{
    // Test logic
}
catch (NoSuchElementException ex)
{
    ErrorObject.RecordError("ElementNotFound", $"Element not found: {ex.Message}");
    CaptureScreenshot();
    throw;
}
catch (WebDriverTimeoutException ex)
{
    ErrorObject.RecordError("Timeout", $"Timeout waiting for element: {ex.Message}");
    CaptureScreenshot();
    throw;
}
finally
{
    // Cleanup
}
```

### Data-Driven Tests

```csharp
[TestMethod]
[DataRow("user1", "password1", true)]
[DataRow("user2", "password2", false)]
[DataRow("invaliduser", "wrongpass", false)]
public void LOGIN_CREDENTIALS_VariousUserTypes(string username, string password, bool shouldSucceed)
{
    var result = LoginWorkflow.AttemptLogin(username, password);
    Assert.AreEqual(shouldSucceed, result.IsSuccess);
}
```

## Environment Configuration

### TestingLocal Flag

Located in `BaseApiDriver.cs` and `BaseUiDriver.cs`:

```csharp
protected static bool TestingLocal = false;  // MUST be false for CI/PR
```

**Local Testing**:
1. Set `TestingLocal = true`
2. Set `cluster` variable to target environment
3. Run tests via Test Explorer
4. **IMPORTANT**: Set back to `false` before committing!

**CI Testing**:
- `TestingLocal = false` (always)
- Cluster set by CI configuration
- Browser set by CI configuration

### Cluster Configuration

Clusters are defined in `AutomationUtilities/Clusters/`:
- TCXX: Test clusters
- HCXX: HC clusters
- SCXX: Staging clusters

## Debugging Failed Tests

### Common Failure Causes

1. **Timing Issues**:
   - Using Thread.Sleep instead of explicit waits
   - Elements not ready when accessed
   - **Fix**: Use WebDriverWait with proper conditions

2. **Stale Element References**:
   - Page refreshed/DOM changed
   - **Fix**: Re-find element after page changes

3. **Element Not Interactable**:
   - Element covered by modal/overlay
   - Element not in viewport
   - **Fix**: Scroll to element, wait for overlays to close

4. **Environment-Specific Issues**:
   - Data exists in one environment but not another
   - Different timing in different environments
   - **Fix**: Make tests environment-agnostic

### Debugging Tools

1. **Screenshots**: Captured automatically on failure
2. **Browser Logs**: Check console logs for JS errors
3. **Test Logs**: Use logging throughout test
4. **Breakpoints**: Run tests in debug mode via Test Explorer

## Code Review Checklist

Before submitting a PR:
- [ ] **JIRA Test cases created and linked to story** (REQUIRED!)
- [ ] Tests pass locally on Chrome, Firefox, and Edge
- [ ] No Thread.Sleep - only explicit waits
- [ ] Page objects follow POM pattern
- [ ] Test naming follows FEATURE_SUBFEATURE_NAME convention
- [ ] ErrorObject used for test tiering
- [ ] Try/Catch/Finally used appropriately
- [ ] Commented code removed
- [ ] TestingLocal = false
- [ ] Tests can run multiple times successfully
- [ ] Code reuses existing page objects/workflows where possible

## Additional Resources

- **ReadMe.txt**: Code standards and review process
- **GettingStarted.txt**: Local test execution guide
- **SeleniumLibrary/Documentation/**: Framework documentation
