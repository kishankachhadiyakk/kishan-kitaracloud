/**@@
#APEX CLASS NAME       :   OpportunityUtilTest
*Description           : Test class for OpportunityACVScheduler and OpportunityACVBatch classes
*                        Verifies the scheduler's ability to execute batch jobs and validate proper batch job creation
*Created By            : Rahul Gelani
*/
@isTest
public class OpportunityACVBatchTest {
    
    /**
     * Creates test data including Account and Opportunities for batch processing tests
     */
    @testSetup
    static void setupTestData() {
        List<Opportunity> createdOpportunities = new List<Opportunity>();
        Account acc = DataFactory.createAccount();
        
        for (Integer i = 1; i <= 4; i++) {
            Opportunity opp = DataFactory.createOpportunityForNj(acc);
        }
    }
    
    /**
     * Tests the scheduler's execute method to ensure it creates and runs a batch job correctly
     * Validates batch job creation, proper class execution, and job status
     */
    @isTest
    static void testSchedulerExecuteMethod() {
        Test.startTest();
        
        Integer batchJobsBeforeExecution = [SELECT COUNT() FROM AsyncApexJob WHERE JobType = 'BatchApex'];
        
        OpportunityACVScheduler scheduler = new OpportunityACVScheduler();
        scheduler.execute(null);
        
        Test.stopTest();
        
        Integer batchJobsAfterExecution = [SELECT COUNT() FROM AsyncApexJob WHERE JobType = 'BatchApex'];
        
        System.assertEquals(batchJobsBeforeExecution + 1, batchJobsAfterExecution, 
                            'Scheduler should create one new batch job');
        
        AsyncApexJob latestBatchJob = [
            SELECT Id, Status, JobType, ApexClass.Name
            FROM AsyncApexJob 
            WHERE JobType = 'BatchApex' 
            ORDER BY CreatedDate DESC 
            LIMIT 1
        ];
        
        System.assertEquals('OpportunityACVBatch', latestBatchJob.ApexClass.Name, 
                            'Scheduler should execute OpportunityACVBatch');
        System.assertNotEquals(null, latestBatchJob.Id, 
                               'Batch job should be created with valid Id');
    }
}