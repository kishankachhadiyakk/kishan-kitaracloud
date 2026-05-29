/**@@
#APEX CLASS NAME       :   ForecastSubmitCtrl
#DESCRIPTION           :   This is test class for ForecastSubmitCtrlTest (Apex Class).
@@**/

@isTest
public class ForecastSubmitCtrlTest {
    /**
     * Create Test data
     */
    @testSetup
    static void setupTestData() {
        // Create User Roles
        UserRole parentRole = new UserRole(Name = 'Manager Role');
        insert parentRole;
        
        UserRole role = new UserRole(Name = 'Test Role', ParentRoleId = parentRole.Id);
        insert role;

        // Fetch Standard User Profile ID
        Id profileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1].Id;

        // Create Users
        User forecastOwner = new User(
            FirstName = 'Forecast',
            LastName = 'Owner',
            Email = 'forecastowner@example.com',
            Username = 'forecastowner@example.com.test' + System.currentTimeMillis(),
            Alias = 'fowner',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = profileId,
            LanguageLocaleKey = 'en_US',
            UserRoleId = role.Id,
            ForecastEnabled = true
        );
        
        User manager = new User(
            FirstName = 'Manager',
            LastName = 'User',
            Email = 'manager@example.com',
            Username = 'manager@example.com.test' + System.currentTimeMillis(),
            Alias = 'mng',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = profileId,
            LanguageLocaleKey = 'en_US',
            UserRoleId = parentRole.Id,
            ForecastEnabled = true
        );
        
        insert new List<User>{forecastOwner, manager};

    }

    @isTest
    static void testSendForecastEmail() {
        User manager = [Select Id, Name, Email from User where FirstName='Manager' Limit 1];
        system.debug('manager@@' + manager);
        
        User forecast = [Select Id, Name, Email from User where FirstName='Forecast' Limit 1];
        ForecastingType forType = [Select Id from ForecastingType where IsActive=true Limit 1];
        
        // Create a ForecastingSubmission
        ForecastingSubmission foreSub = new ForecastingSubmission();
        foreSub.ForecastOwnerId = forecast.Id;
        foreSub.ForecastingTypeId = forType.Id;
        foreSub.Note = 'Test Note';
        //foreSub.SubmissionDateTime = system.now(); // Ensure this value is set
        //insert foreSub;  // Insert the ForecastingSubmission record to ensure it has an ID
        
        Period pe = [Select id, FullyQualifiedLabel, EndDate, StartDate from Period Limit 1];
        system.debug('pe+pe+pe'+pe);
        
        Map<String, Decimal> mapcategorywithAmount = new Map<String, Decimal>();
        mapcategorywithAmount.put('BestCaseOnly', 115000);
        mapcategorywithAmount.put('ClosedOnly', 10000);
        mapcategorywithAmount.put('CommitOnly', 12000);
        mapcategorywithAmount.put('MostLikelyOnly', 11000);
        mapcategorywithAmount.put('PipelineOnly', 13000);
        
        Test.startTest();
        system.debug('foreSub@@' + foreSub);
        system.debug('mapcategorywithAmount@@' + mapcategorywithAmount);
        String nnote = 'test note by kishan'; 
        // Call the method
        ForecastSubmitCtrl.sendForecastEmail(nnote);
        ForecastSubmitCtrl.sendEmailtoManager(manager, foreSub, mapcategorywithAmount, pe, nnote);
        
        Test.stopTest();
    }
    
    @isTest
    static void testSendForecastEmailV1() {
        User manager = [Select Id, Name, Email from User where FirstName='Manager' Limit 1];
        system.debug('manager@@' + manager);
        
        User forecast = [Select Id, Name, Email from User where FirstName='Forecast' Limit 1];
        ForecastingType forType = [Select Id from ForecastingType where IsActive=true Limit 1];
        
        List<ForecastingSubmission> lstSub = new List<ForecastingSubmission>();
        // Create a ForecastingSubmission
        ForecastingSubmission foreSub = new ForecastingSubmission();
        foreSub.ForecastOwnerId = forecast.Id;
        foreSub.ForecastingTypeId = forType.Id;
        foreSub.Note = 'Test Note';
        lstSub.add(foreSub);
        ForecastingSubmission foreSubv1 = new ForecastingSubmission();
        foreSubv1.ForecastOwnerId = forecast.Id;
        foreSubv1.ForecastingTypeId = forType.Id;
        foreSubv1.Note = 'Test Note';
        lstSub.add(foreSubv1);
        //foreSub.SubmissionDateTime = system.now(); // Ensure this value is set
        //insert foreSub;  // Insert the ForecastingSubmission record to ensure it has an ID
        
        Period pe = [Select id, FullyQualifiedLabel, EndDate, StartDate from Period Limit 1];
        system.debug('pe+pe+pe'+pe);
        
        Map<String, Decimal> mapcategorywithAmount = new Map<String, Decimal>();
        mapcategorywithAmount.put('BestCaseOnly', 115000);
        mapcategorywithAmount.put('ClosedOnly', 10000);
        mapcategorywithAmount.put('CommitOnly', 12000);
        mapcategorywithAmount.put('MostLikelyOnly', 11000);
        mapcategorywithAmount.put('PipelineOnly', 13000);
        
        Test.startTest();
        system.debug('foreSub@@' + foreSub);
        system.debug('mapcategorywithAmount@@' + mapcategorywithAmount);
        String nnote = 'test note by kishan'; 
        // Call the method
        ForecastSubmitCtrl.sendForecastEmail(nnote);
        ForecastSubmitCtrl.sendEmailtoManager(manager, lstSub, null, null, nnote);
        
        Test.stopTest();
    }
}