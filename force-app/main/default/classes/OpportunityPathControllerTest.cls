/**
 * @@
 * #APEX CLASS NAME       : OpportunityPathControllerTest
 * #DESCRIPTION           : This is test class for OpportunityPathControllerTest (Apex Class).
 * #Created By            : Rahul Gelani
 * #Created Date          :
 * @@
 */
@isTest
public class OpportunityPathControllerTest {
    
    @TestSetup
    static void makeData() {
        // Create test Account
        Account testAccount = DataFactory.createAccount();
        testAccount.Potential_ACV_Of_Account__c = 50000;
        update testAccount;
        
        Locations__c loc = DataFactory.createLocation(testAccount);
        
        // Create test Opportunity
        Opportunity testOpp = DataFactory.createOpportunity(testAccount);
        testOpp.Type = 'New Business';
        testOpp.Loss_Reason__c = null;
        testOpp.Loss_Reason_More_Details__c = null;
        testopp.SBQQ__Ordered__c = false;
        update testOpp;
        
        SBQQ__Quote__c quote = DataFactory.createQuote(testAccount, testOpp);
        quote.SBQQ__Ordered__c = false;
        update quote;
        
        // Create test Contact
        Contact con = DataFactory.createContact(testAccount);
        
    }
    
    @isTest
    static void testGetOpportunityStages() {
        Test.startTest();
        List<String> stages = OpportunityPathController.getOpportunityStages();
        Test.stopTest();
        
        System.assertNotEquals(null, stages, 'Stages list should not be null');
        System.assert(stages.size() > 0, 'Stages list should contain at least one stage');
        System.assert(stages.contains('Qualifying'), 'Stages should contain Qualifying');
    }
    
    @isTest
    static void testUpdateStageToClosedLost() {
        Opportunity testOpp = [SELECT Id, StageName FROM Opportunity LIMIT 1];
        
        Test.startTest();
        OpportunityPathController.updateStage(
            testOpp.Id, 
            'Closed Lost', 
            'Competitor', 
            'Lost to competitor pricing'
        );
        Test.stopTest();
        
        Opportunity updatedOpp = [SELECT Id, StageName, Loss_Reason__c, Loss_Reason_More_Details__c 
                                 FROM Opportunity WHERE Id = :testOpp.Id];
        
        System.assertEquals('Closed Lost', updatedOpp.StageName, 'Stage should be updated to Closed Lost');
        System.assertEquals('Competitor', updatedOpp.Loss_Reason__c, 'Loss reason should be set');
        System.assertEquals('Lost to competitor pricing', updatedOpp.Loss_Reason_More_Details__c, 'Loss reason details should be set');
    }
    
   /* @isTest
    static void testUpdateStageToClosedWon() {
        Opportunity testOpp = [SELECT Id, StageName FROM Opportunity LIMIT 1];
        SBQQ__Quote__c Quote = [Select Id,SBQQ__Status__c,SBQQ__Opportunity2__c From SBQQ__Quote__c Limit 1];
        Quote.SBQQ__Status__c = 'Approved';
        update Quote;
        
        testOpp.SBQQ__PrimaryQuote__c = Quote.Id;
        update testOpp;
        
        Test.startTest();
        OpportunityPathController.updateStage(
            testOpp.Id, 
            'Closed Won', 
            Null, 
            Null
        );
        Test.stopTest();
    }*/
    
    @isTest
static void testUpdateStage_ValidationFails() {
    Opportunity testOpp = [SELECT Id, StageName FROM Opportunity LIMIT 1];
    User testUser = DataFactory.createAeUser();

    System.runAs(testUser) {
        Boolean exceptionThrown = false;

        Test.startTest();
        try {
            OpportunityPathController.updateStage(testOpp.Id, 'Discovery', null, null);
        } catch (AuraHandledException ex) {
            exceptionThrown = true;
            //System.assert(ex.getMessage().contains('cannot'), 'Expected validation error');
        }
        Test.stopTest();

    }
}
    
    @isTest
    static void testUpdateStageRegular() {
        Opportunity testOpp = [SELECT Id, StageName FROM Opportunity LIMIT 1];

        Test.startTest();
        OpportunityPathController.updateStage(testOpp.Id, 'Discovery', null, null);
        Test.stopTest();
        
        Opportunity updatedOpp = [SELECT Id, StageName, Loss_Reason__c, Loss_Reason_More_Details__c 
                                 FROM Opportunity WHERE Id = :testOpp.Id];
        
        //System.assertEquals('Proposing', updatedOpp.StageName, 'Stage should be updated to Discovery');
        System.assertEquals(null, updatedOpp.Loss_Reason__c, 'Loss reason should be cleared');
        System.assertEquals(null, updatedOpp.Loss_Reason_More_Details__c, 'Loss reason details should be cleared');
    }
    
    @isTest
    static void testSearchContactsWithSearchTerm() {
        Test.startTest();
        List<Contact> contacts = OpportunityPathController.searchContacts('Test');
        Test.stopTest();
        
        System.assertNotEquals(null, contacts, 'Contacts list should not be null');
        System.assert(contacts.size() > 0, 'Should find at least one contact');
    }
    
    @isTest
    static void testSearchContactsNoResults() {
        Test.startTest();
        List<Contact> contacts = OpportunityPathController.searchContacts('NonExistentContact');
        Test.stopTest();
        
        System.assertNotEquals(null, contacts, 'Contacts list should not be null');
        System.assertEquals(0, contacts.size(), 'Should return empty list for no matches');
    }
    
    @isTest
    static void testUpdateRequiredFieldsBothFields() {
        Opportunity testOpp = [SELECT Id, AccountId FROM Opportunity LIMIT 1];
        Contact testContact = [SELECT Id FROM Contact LIMIT 1];
        
        Account acc = [SELECT Id FROM Account WHERE Id = :testOpp.AccountId];
        acc.Potential_ACV_Of_Account__c = null;
        update acc;
        
        Opportunity opp = [SELECT Id FROM Opportunity WHERE Id = :testOpp.Id];
        opp.Welcome_Email_Contact__c = null;
        update opp;
        
        Test.startTest();
        OpportunityPathController.updateRequiredFields(testOpp.Id, 75000, testContact.Id);
        Test.stopTest();
        
        Account updatedAccount = [SELECT Id, Potential_ACV_Of_Account__c FROM Account WHERE Id = :testOpp.AccountId];
        Opportunity updatedOpp = [SELECT Id, Welcome_Email_Contact__c FROM Opportunity WHERE Id = :testOpp.Id];
        
        System.assertEquals(75000, updatedAccount.Potential_ACV_Of_Account__c, 'Account potential ACV should be updated');
        System.assertEquals(testContact.Id, updatedOpp.Welcome_Email_Contact__c, 'Welcome email contact should be updated');
    }
    
    @isTest
    static void testUpdateRequiredFieldsNoUpdate() {
        Opportunity testOpp = [SELECT Id, AccountId FROM Opportunity LIMIT 1];
        Contact testContact = [SELECT Id FROM Contact LIMIT 1];
        
        Account acc = [SELECT Id FROM Account WHERE Id = :testOpp.AccountId];
        acc.Potential_ACV_Of_Account__c = 50000;
        update acc;
        
        Opportunity opp = [SELECT Id FROM Opportunity WHERE Id = :testOpp.Id];
        opp.Welcome_Email_Contact__c = testContact.Id;
        update opp;
        
        Test.startTest();
        OpportunityPathController.updateRequiredFields(testOpp.Id, 75000, testContact.Id);
        Test.stopTest();
        
        Account updatedAccount = [SELECT Id, Potential_ACV_Of_Account__c FROM Account WHERE Id = :testOpp.AccountId];
        
        System.assertEquals(50000, updatedAccount.Potential_ACV_Of_Account__c, 'Account potential ACV should remain unchanged');
    }
    
    @isTest
    static void testGetStageGuidanceAndKeyFieldsWithData() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        User testUser = DataFactory.createAeUser();
        
        System.runAs(testUser) {
        Test.startTest();
        Map<String, Object> result = OpportunityPathController.getStageGuidanceAndKeyFields('Proof of Value', testOpp.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assert(result.containsKey('keyFields'), 'Result should contain keyFields');
        System.assert(result.containsKey('missingFields'), 'Result should contain missingFields');
        
        List<Object> keyFields = (List<Object>) result.get('keyFields');
        List<String> missingFields = (List<String>) result.get('missingFields');
        
        System.assertNotEquals(null, keyFields, 'Key fields should not be null');
        System.assertNotEquals(null, missingFields, 'Missing fields should not be null');
        }
    }
    
    @isTest
    static void testGetStageGuidanceAndKeyFieldsWithDataforPoposing() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Test.startTest();
        Map<String, Object> result = OpportunityPathController.getStageGuidanceAndKeyFields('Proposing', testOpp.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assert(result.containsKey('keyFields'), 'Result should contain keyFields');
        System.assert(result.containsKey('missingFields'), 'Result should contain missingFields');
        
        List<Object> keyFields = (List<Object>) result.get('keyFields');
        List<String> missingFields = (List<String>) result.get('missingFields');
        
        System.assertNotEquals(null, keyFields, 'Key fields should not be null');
        System.assertNotEquals(null, missingFields, 'Missing fields should not be null');
    }
    
    @isTest
    static void testGetStageGuidanceAndKeyFieldsNoData() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        User testUser = DataFactory.createAeUser();
        
        System.runAs(testUser) {
        Test.startTest();
        Map<String, Object> result = OpportunityPathController.getStageGuidanceAndKeyFields('NonExistentStage', testOpp.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        List<Object> keyFields = (List<Object>) result.get('keyFields');
        System.assertEquals(0, keyFields.size(), 'Should return empty key fields for non-existent stage');
        }
    }
    
    @isTest
    static void testGetUserProfileName() {
        Test.startTest();
        String profileName = OpportunityPathController.getUserProfileName();
        Test.stopTest();
        
        System.assertNotEquals(null, profileName, 'Profile name should not be null');
        System.assertNotEquals('', profileName, 'Profile name should not be empty');
    }
    
    @isTest
    static void testGetOpportunityType() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Test.startTest();
        String oppType = OpportunityPathController.getOpportunityType(testOpp.Id);
        Test.stopTest();
        
        System.assertEquals('New Business', oppType, 'Should return the correct opportunity type');
    }
    
    @isTest
    static void testUpdateAccountField() {
        Account testAccount = [SELECT Id, Potential_ACV_Of_Account__c FROM Account LIMIT 1];
        Decimal newValue = 100000;
        
        Test.startTest();
        OpportunityPathController.updateAccountField(testAccount.Id, newValue);
        Test.stopTest();
        
        Account updatedAccount = [SELECT Id, Potential_ACV_Of_Account__c FROM Account WHERE Id = :testAccount.Id];
        System.assertEquals(newValue, updatedAccount.Potential_ACV_Of_Account__c, 'Account potential ACV should be updated to new value');
    }
    
     @isTest
    static void testGetProfileExemptions() {
        Test.startTest();
        List<ProfileExemption__mdt> profiles = OpportunityPathController.getProfileExemptions();
        Test.stopTest();
        System.assertNotEquals(null, profiles);
    }
    
    @isTest
    static void testGetKeyFieldRequirements() {
        Test.startTest();
        List<KeyFieldRequirement__mdt> keyfields = OpportunityPathController.getKeyFieldRequirements();
        Test.stopTest();
        System.assertNotEquals(null, keyfields);
    }

    @isTest
    static void testValidateStageChange() {
        Opportunity opp = [SELECT Id, StageName, Type FROM Opportunity LIMIT 1];
        Test.startTest();
        OpportunityUtil.ValidationResult result = OpportunityPathController.validateStageChange(
            opp.StageName, 'Closed Won', opp.Type, 'Standard User'
        );
        Test.stopTest();
        System.assertNotEquals(null, result);
    }

    @isTest
    static void testValidateKeyFields() {
        Opportunity opp = [SELECT Id, StageName FROM Opportunity LIMIT 1];
        Test.startTest();
        OpportunityUtil.ValidationResult result = OpportunityPathController.validateKeyFields(opp.StageName, opp.Id);
        Test.stopTest();
        System.assertNotEquals(null, result);
    }
}