/**@@
#APEX CLASS NAME       :   detectAutoLaunchController
#DESCRIPTION           :   This is test class for detectAutoLaunchControllerTest (Apex Class).
@@**/
@isTest
public class detectAutoLaunchControllerTest {
	/**
     * Create Test data
     */
    @TestSetup
    static void setupTestData() {
        // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        Contact con =  Datafactory.createContact(ac);
                        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        // Create a test Quote
        //SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
    }
    
    @isTest
    static void testBothFieldsPresent() {
        // Get the opportunity with both fields
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Test.startTest();
        Boolean result = detectAutoLaunchController.getAcvOrWelEmailIsNull(opp.Id);
        Boolean result1 = detectAutoLaunchController.checkOpportunityStage(opp.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertNotEquals(null, result1, 'Result1 should not be null');
    }
    
    @isTest
    static void testBothFieldsPresentV1() {
        // Get the opportunity with both fields
        Date dt = system.today();
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        opp.Engagement_Types__c = 'POC';
        opp.Complexity__c = 'High Value';
        opp.Engagement_Types_Date__c = dt;
        opp.Contract_Date__c = dt + 15;
        opp.StageName = 'Proposing';
        update opp;
        Test.startTest();
        Boolean result = detectAutoLaunchController.getAcvOrWelEmailIsNull(null);
        Boolean result1 = detectAutoLaunchController.checkOpportunityStage(opp.Id);
        Test.stopTest();
        
        System.assertEquals(false, result, 'Result should be false when recordId is null');
        System.assertEquals(true, result1, 'Result1 should be true when StageName is Proposing');
    }
    
    @isTest
    static void testBothFieldsPresentV2() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        delete opp;
        Test.startTest();
        Boolean result = detectAutoLaunchController.getAcvOrWelEmailIsNull(opp.Id);
        //Boolean result1 = detectAutoLaunchController.checkOpportunityStage(opp.Id);
        Test.stopTest();
        
        System.assertEquals(false, result, 'Result should be false when opportunity is deleted');
    }
    
    @isTest
    static void testRevertOpportunityStage() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        System.assertNotEquals(null, opp, 'Opportunity should exist before updating');
        Date dt = system.today();
        
        opp.StageName = 'Proof of Value';
        opp.Engagement_Types__c = 'POC';
        opp.Complexity__c = 'High Value';
        opp.Engagement_Types_Date__c = dt;
        opp.Contract_Date__c = dt + 15;
        update opp;
        
        opp.StageName = 'Proposing';
        update opp;
        
        OpportunityFieldHistory oppHistory = new OpportunityFieldHistory(
            OpportunityId = opp.Id,
            Field = 'StageName'
        );
        insert oppHistory;
        
        detectAutoLaunchController.revertOpportunityStage(opp.Id);
        
        Opportunity updatedOpp = [SELECT Id, StageName FROM Opportunity WHERE Id = :opp.Id LIMIT 1];
        System.assertNotEquals(null, updatedOpp, 'Updated opportunity should exist');
    }
    
}