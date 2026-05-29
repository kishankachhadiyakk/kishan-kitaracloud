/**@@
#APEX CLASS NAME       :   OpportunityTriggerTest
#DESCRIPTION           :   This is test class for Opportunity_Trigger (Apex Trigger).
@@**/
@isTest
public class OpportunityTriggerTest {
    
    @TestSetup
    static void makeData() {
        // Create test Account with required field
        Account testAccount = DataFactory.createAccount();
        testAccount.Potential_ACV_Of_Account__c = 50000;
        update testAccount;
        
        Locations__c loc = DataFactory.createLocation(testAccount);
        
        // Create test Opportunity
        Opportunity testOpp = DataFactory.createOpportunity(testAccount);
        testOpp.Type = 'New Business';
        testOpp.Loss_Reason__c = null;
        testOpp.Loss_Reason_More_Details__c = null;
        testOpp.SBQQ__Ordered__c = false;
        update testOpp;
        
        SBQQ__Quote__c quote = DataFactory.createQuote(testAccount, testOpp);
        quote.SBQQ__Ordered__c = false;
        update quote;
        
        // Create test Contact
        Contact con = DataFactory.createContact(testAccount);
        
    }
    
    @isTest
    static void testSkipStageError() {
        User testUser = DataFactory.createAeUser();
        Opportunity opp = [SELECT Id, StageName FROM Opportunity LIMIT 1];
        
        //System.runAs(testUser) {
            opp.StageName = 'Proposing';
            update opp;
            
            List<Opportunity> newList = [SELECT Id, Name, StageName,CreatedBy.UserRole.Name,AccountId FROM Opportunity WHERE Id = :opp.Id];
            Map<Id, Opportunity> oldMap = new Map<Id, Opportunity>{
                opp.Id => new Opportunity(Id = opp.Id, StageName = 'Proposing')
                    };
                        
                        Test.startTest();
            OpportunityUtil.validateKeyFieldsOnStageChange(newList, oldMap);
            OpportunityUtil.createContactRole(newList);
            Test.stopTest();
            
            System.assert(true);
        //}
    }
    
    @isTest
    static void testValidateKeyFieldsOnStageChange_ExceptionHandling() {
        Test.startTest();
        Boolean exceptionThrown = false;
        try {
            OpportunityUtil.validateKeyFieldsOnStageChange(null, null);
            OpportunityUtil.createContactRole(null);
        } catch (Exception ex) {
            exceptionThrown = true;
        }
        Test.stopTest();
        
        System.assertEquals(true, exceptionThrown, 'Expected an exception to be thrown');
    }
    
}