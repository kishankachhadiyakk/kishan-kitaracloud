/**@@
#APEX CLASS NAME       :   BatchUpdate6QAWorkStatustest
#DESCRIPTION           :   This is test class for BatchUpdate6QAWorkStatus (Apex Class).
@@**/
@isTest
public class BatchUpdate6QAWorkStatustest {
	
     @TestSetup
    static void makeData() {
        // Create test Account
        Account testAccount = DataFactory.createAccount();
        testAccount.X6Sense_Segment_Name__c = 'Unworked 6QAs - Segment A';
        update testAccount;        
    }
    
    @isTest
    static void testBatchExecution() {
        // Create test Accounts
        List<Account> testAccounts = [Select Id, X6Sense_Segment_Name__c From Account];

        Test.startTest();
        BatchUpdate6QAWorkStatus batch = new BatchUpdate6QAWorkStatus();
        Database.executeBatch(batch, 1);
        Test.stopTest();

        // Fetch updated accounts
        List<Account> updatedAccounts = [
            SELECT Id, X6Sense_Segment_Name__c, Is_6QA_Work_Status__c
            FROM Account
            WHERE Id IN :testAccounts
        ];

        // Assertions
        for (Account acc : updatedAccounts) {
            if (acc.X6Sense_Segment_Name__c.contains('Unworked 6QAs')) {
                System.assertEquals(false, acc.Is_6QA_Work_Status__c, 'Should be marked false for unworked 6QAs');
            } else {
                System.assertEquals(true, acc.Is_6QA_Work_Status__c, 'Should be marked true otherwise');
            }
        }
    }
    
    @isTest
    static void testBatchExecutionwithnullsegment() {
        // Create test Accounts
        List<Account> testAccounts = [Select Id, X6Sense_Segment_Name__c From Account];
        testAccounts[0].X6Sense_Segment_Name__c = '';
        update testAccounts;

        Test.startTest();
        BatchUpdate6QAWorkStatus batch = new BatchUpdate6QAWorkStatus();
        Database.executeBatch(batch, 1);
        Test.stopTest();

        // Fetch updated accounts
        List<Account> updatedAccounts = [
            SELECT Id, X6Sense_Segment_Name__c, Is_6QA_Work_Status__c
            FROM Account
            WHERE Id IN :testAccounts
        ];

        // Assertions
        for (Account acc : updatedAccounts) {
                System.assertEquals(true, acc.Is_6QA_Work_Status__c, 'Should be marked true otherwise');
            }
    }
    
    @isTest
    static void testExecute() {

        Test.startTest();
        
        ScheduleUpdate6QAWorkStatus schedulable = new ScheduleUpdate6QAWorkStatus();
        
		Datetime dt = Datetime.now().addMinutes(1);

        // Build valid CRON expression: Seconds Minutes Hours Day_of_month Month Day_of_week Year
        String cronExp = String.format('0 {0} {1} {2} {3} ? {4}', new List<String>{
            String.valueOf(dt.minute()),
            String.valueOf(dt.hour()),
            String.valueOf(dt.day()),
            String.valueOf(dt.month()),
            String.valueOf(dt.year())
        });
        String jobId = System.schedule('Test Scheduled Job', cronExp, schedulable);

        Test.stopTest();

    }
}