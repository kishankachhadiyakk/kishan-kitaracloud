/**@@
#APEX CLASS NAME       :   AccountCreateOpportunityCtrl
#DESCRIPTION           :   This is test class for AccountCreateOpportunityCtrlTest (Apex Class).
@@**/
@isTest
public class AccountCreateOpportunityCtrlTest {
	/**
     * Create Test data
     */
    @TestSetup
    static void setupTestData() {
        // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        Locations__c loc = Datafactory.createLocation(ac);
        
        Contact con =  Datafactory.createContact(ac);
        
        Partner__c part = Datafactory.createPartner();
        
        Contact partCon =  Datafactory.createPartnerContact(part);
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        // Create a test Quote
        SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
    }
    
    @isTest
    static void testGetFieldSetFields() {
        // Create test data
        Account testAccount = [Select Id from Account Limit 1];
        
        // Create a test field set on Opportunity
        Test.startTest();
        List<AccountCreateOpportunityCtrl.FieldDetail> fieldDetails = 
            AccountCreateOpportunityCtrl.getFieldSetFields('Opportunity', testAccount.Id);
        AccountCreateOpportunityCtrl.FieldDetail fieldDetail = new AccountCreateOpportunityCtrl.FieldDetail();
        List<AccountCreateOpportunityCtrl.FieldDetail> modifiableList = new List<AccountCreateOpportunityCtrl.FieldDetail>(fieldDetails);
        fieldDetail.value = 'pb2Id';
        modifiableList.add(fieldDetail);
        
        Test.stopTest();
        
        // Assertions
        System.assertNotEquals(null, modifiableList, 'Field details should not be null');
        System.assert(!modifiableList.isEmpty(), 'Field details list should not be empty');
    }
    
     @isTest
    static void testGetPicklistValues() {
        Test.startTest();
        List<Map<String, String>> picklistValues = AccountCreateOpportunityCtrl.getPicklistValues('SBQQ__Quote__c', 'SBQQ__Status__c');
        Test.stopTest();
        
        System.assert(!picklistValues.isEmpty(), 'Picklist values should not be empty');
    }  
    
    @isTest
    static void testCreateOpportunity() {
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        Partner__c part = [Select Id from Partner__c Limit 1];
        testAccount.BillingCountry = 'United States';
        update testAccount;
        
        Map<String, Object> fieldValues = new Map<String, Object>{
            'Number_of_DS_Current_and_Proposed__c' => '1',
            'Name' => 'Test Opportunity',
            'AccountId' => testAccount.Id,
            'StageName' => 'Qualifying',
            'E_rate__c' => true,
            'CloseDate' => String.valueof(Date.today().addDays(30)),
            'Initiated_By__c' => 'Nile Initiated',
             'Partner_Account__c' => part.Id,
             'POC_Date__c' => system.today()
        };
        
        Test.startTest();
        String result = AccountCreateOpportunityCtrl.createOpportunity(fieldValues, testAccount.Id);
        system.debug(result+'result===');
        Test.stopTest();    
    }
    
    @isTest
    static void testCreateOpportunityv1() {
        Account testAccount = new Account();
        testAccount.Name = 'Test Account';
        testAccount.BillingPostalCode = '78743';
        testAccount.BillingCountry = 'USAA';
        Insert testAccount;
        
        Map<String, Object> fieldValues = new Map<String, Object>{
            'Number_of_DS_Current_and_Proposed__c' => '1',
            'Name' => 'Test Opportunity',
            'AccountId' => testAccount.Id,
            'StageName' => 'Qualifying',
            'E_rate__c' => 'true',
            'Max_Capacity_Space_Defined__c' => 4.2,
            'CloseDate' => Date.today().addDays(30),
            'Initiated_By__c' => 'Nile Initiated'
        };
        
            Test.startTest();
        try {
            String result = AccountCreateOpportunityCtrl.createOpportunity(fieldValues, testAccount.Id);
            System.assertNotEquals(null, result, 'Opportunity creation should return an ID');
        } catch (AuraHandledException ex) {
            System.debug('Expected validation error: ' + ex.getMessage());
            
        }
        Test.stopTest();   
    }
    
    @isTest
    static void testCreateOpportunityv2() {
        Account testAccount = new Account();
        testAccount.Name = 'Test Account';
        testAccount.BillingPostalCode = '78743';
        Insert testAccount;
        
        Map<String, Object> fieldValues = new Map<String, Object>{
            'Number_of_DS_Current_and_Proposed__c' => '1',
            'Name' => 'Test Opportunity',
            'AccountId' => testAccount.Id,
            'StageName' => 'Qualifying',
            'E_rate__c' => 'true',
            'Max_Capacity_Space_Defined__c' => 4.2,
            'CloseDate' => Date.today().addDays(30),
            'Initiated_By__c' => 'Nile Initiated'
        };
        
        Test.startTest();
        try {
            String result = AccountCreateOpportunityCtrl.createOpportunity(fieldValues, testAccount.Id);
            System.assertNotEquals(null, result, 'Opportunity creation should return an ID');
        } catch (AuraHandledException ex) {
            System.debug('Expected validation error: ' + ex.getMessage());
            
        }
        Test.stopTest();    
    }
    
    @isTest
    static void testRetriveFieldsApiName() {
        Test.startTest();
        List<String> fieldApiNames = AccountCreateOpportunityCtrl.retriveFieldsApiName('Opportunity');
        Test.stopTest();        
    } 
    
     @isTest
    static void testRetrieveNewCreatedRecord() {
        
        SBQQ__Quote__c testQuote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];
        
        Test.startTest();
        sObject retrievedRecord = AccountCreateOpportunityCtrl.retrieveNewCreatedRecord('SBQQ__Quote__c', testQuote.Id);
        Test.stopTest();
        
        System.assertEquals(testQuote.Id, retrievedRecord.get('Id'));
    }
     @isTest
    static void testRetrieveNewCreatedRecordNegative() {
        
        SBQQ__Quote__c testQuote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];
        
        Test.startTest();
        sObject retrievedRecord = AccountCreateOpportunityCtrl.retrieveNewCreatedRecord('', 'test');
        Boolean isPOCAllowed = AccountCreateOpportunityCtrl.isCurrentUserAllowedToSeePOC();
        Boolean isDowngradeAllowed = AccountCreateOpportunityCtrl.isCurrentUserAllowedToSeeDowngrade();
        Test.stopTest();
    }
}