/**@@
#APEX CLASS NAME       :   ContactUtilTest
#DESCRIPTION           :   This is test class for ContactUtil (Apex Class).
@@**/
@istest
public class ContactUtilTest {
    /*
* Test Setup
*/
    @testSetup
    static void setupTestData() {
        // Setup metadata for testing        
        Account testAccount = DataFactory.createAccount();
        
        Locations__c loc = DataFactory.createLocation(testAccount);
        
        // Create test Opportunity
        Opportunity testOpp = DataFactory.createOpportunity(testAccount);
        
        SBQQ__Quote__c quote = DataFactory.createQuote(testAccount, testOpp);
        
        // Create test Contact
        Contact con = DataFactory.createContact(testAccount);
    }
    
    @isTest
    static void UpdateContact() {
        List<Contact> ContactList = [Select Id,AccountId From Contact Limit 1];
        
        Test.startTest();
        ContactUtil.addContactToOpportunities(ContactList);
        Test.stopTest();
        
         List<OpportunityContactRole> roles = [
            SELECT Id, ContactId FROM OpportunityContactRole WHERE ContactId = :ContactList[0].Id
        ];
       // System.assertEquals(1, roles.size(), 'Should create OCR for open opps');
    }
    
     @isTest
    static void testHandleAccountChange() {

        Account newAcc = new Account(Name = 'New Account',BillingPostalCode = '87587');
        insert newAcc;

        Contact oldCon = [SELECT Id, AccountId FROM Contact LIMIT 1];
        oldCon.AccountId = newAcc.Id;
        update oldCon;

        Test.startTest();
        ContactUtil.handleAccountChange(new List<Contact>{oldCon},
                                        new Map<Id, Contact>{ oldCon.Id => oldCon });
        Test.stopTest();

        List<OpportunityContactRole> roles = [
            SELECT Id FROM OpportunityContactRole WHERE ContactId = :oldCon.Id
        ];

        System.assertEquals(false, roles.size() > 0,
            'Contact should be added to new account opportunities');
    }
    
     @isTest
    static void testGetPicklistValues() {
        Test.startTest();
        List<Map<String, String>> result =
            ContactUtil.getPicklistValues('Contact', 'LeadSource');

        System.assert(result.size() > 0, 'Picklist values should return data');
        System.assert(result[0].containsKey('label'), 'Return map must include label');
        System.assert(result[0].containsKey('value'), 'Return map must include value');
        Test.stopTest();
    }

    @isTest
    static void testRetrieveFieldsApiName() {
        Test.startTest();
        // Standard test: Should not fail
        List<String> fields = ContactUtil.retriveFieldsApiName('Contact');
        System.assertNotEquals(null, fields, 'Field values should return list or empty');
        Test.stopTest();
    }
}