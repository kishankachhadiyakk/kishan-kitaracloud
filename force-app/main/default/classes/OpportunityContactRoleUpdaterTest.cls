@isTest
public class OpportunityContactRoleUpdaterTest {
	@testSetup
    static void setup() {
        // Create test account
        Account acc = DataFactory.createAccount();
        
        // Create test contact
        Contact testContact = Datafactory.createContact(acc);
    }
    
    @isTest
    static void testRecomputeContactRoles_AddRoles() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        List<Contact> contacts = [SELECT Id FROM Contact ORDER BY LastName];
        
        // Create opportunity with all buyer fields populated
        Opportunity opp = new Opportunity(
            Name = 'Test Opp',
            AccountId = acc.Id,
            StageName = 'Qualifying',
        	CloseDate = Date.today().addDays(30),
        	Billing_Address__CountryCode__s = 'US',
        	Initiated_By__c = 'Nile Initiated',
        	X3rd_Party_Details__c = 'test Details',
        	Pricebook2Id = Test.getStandardPricebookId(),
            Coach1__c = contacts[0].Id,
            Economic_Buyer__c = contacts[0].Id,
            Technical_Buyer__c = contacts[0].Id,
            User_Buyer__c = contacts[0].Id
        );
        insert opp;
        
        Test.startTest();
        OpportunityContactRoleUpdater.Input input = new OpportunityContactRoleUpdater.Input();
        input.opportunityId = opp.Id;
        OpportunityContactRoleUpdater.recomputeRoles(new List<OpportunityContactRoleUpdater.Input>{input});
        Test.stopTest();
        
    }
}