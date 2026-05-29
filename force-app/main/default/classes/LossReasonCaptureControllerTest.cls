/**@@
#APEX CLASS NAME       :   LossReasonCaptureController
#DESCRIPTION           :   This is test class for LossReasonCaptureControllerTest (Apex Class).
@@**/
@isTest
public class LossReasonCaptureControllerTest {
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
        
    }
    
    @isTest
    static void testBothFieldsPresent() {
        // Get the opportunity with both fields
        Opportunity opp = [SELECT Id,StageName,Loss_Reason__c FROM Opportunity LIMIT 1];
        opp.StageName = 'Closed Lost';
        opp.Loss_Reason__c = 'Duplicate Opportunity';
		update opp;
        
        OpportunityFieldHistory oppHistory = new OpportunityFieldHistory(
            OpportunityId = opp.Id,
            Field = 'StageName'
        );
        insert oppHistory;

        Test.startTest();
        Boolean result = LossReasonCaptureController.checkIfClosedLostStage(opp.Id);
        Boolean result1 = LossReasonCaptureController.updateLossReasonDetails(opp.Id, 'Test details');
        Test.stopTest();
        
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
        opp.StageName = 'Closed Lost';
        opp.Loss_Reason__c = 'Inherited From Previous AE - No Notes';
        update opp;
        
        OpportunityFieldHistory oppHistory = new OpportunityFieldHistory(
            OpportunityId = opp.Id,
            Field = 'StageName'
        );
        insert oppHistory;
        
        Test.startTest();
        Boolean result = LossReasonCaptureController.checkIfClosedLostStage(null);
        Boolean result1 = LossReasonCaptureController.updateLossReasonDetails(opp.Id, 'Test details V1');
        Test.stopTest();  
    }
    
    @isTest
    static void testBothFieldsPresentV2() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        delete opp;
        Test.startTest();
        Boolean result = LossReasonCaptureController.checkIfClosedLostStage(opp.Id);
        //Boolean result1 = LossReasonCaptureController.updateLossReasonDetails(opp.Id, 'Test details');
        Test.stopTest();  
    }
    
   /* @isTest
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
        
        opp.StageName = 'Closed Lost';
        opp.Loss_Reason__c = 'Concern for company viability';
        update opp;
        
        try {
            LossReasonCaptureController.revertOpportunityStage(opp.Id);
        } catch (Exception e) {
            // Handle exception if field history tracking is not enabled
            System.debug('Exception in revert: ' + e.getMessage());
        }
    }*/
    
}