/**@@
#TRIGGER NAME          :    LocationsTrigger
#HANDLER CLASS NAME    :    TriggerLocationsHandler
#HELPER CLASS NAME     :    TriggerLocationsHelper
#TEST CLASS			   :	LocationsTriggerTest
#DESCRIPTION           :    Do not allow User to update the Location, If Parent Account has Closed won Opportunity and Order Created.  
@@**/
@isTest
public class LocationsTriggerTest {
    /**
* @description Test setup method to create test data for all test methods in this class
* This method runs once before any test method and creates a complete set of test data
* including Account, Opportunity, Product, Pricebook, Quote, and Location records
*/
    @TestSetup
    static void setupTestData() {
        // Create a test Account
        Account testAccount = DataFactory.createAccount();
        
        // update Standard Pricebook
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        
        // Create test product
        Product2 testProduct = DataFactory.createProduct();
        
        // Create Pricebook Entry for Standard Pricebook
        PricebookEntry standardPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
        
        // Create a test Opportunity with Standard Pricebook
        Opportunity opp = DataFactory.createOpportunity(testAccount);
        
        // Create an Opportunity Line Item to satisfy PricebookEntryId requirement
        OpportunityLineItem oppLineItem = DataFactory.createOpportunityLineItem(opp, standardPricebookEntry, testProduct);
        
        // Create test location
        Locations__c testLocation = new Locations__c(
            Name = 'Test Location',
            Account__c = testAccount.Id,
            Address__Street__s = 'Test Street',
            State_Code__c = 'GJ',
            Floor__c = '1,2'
        );
        insert testLocation;
        
        // Create a test Quote
        SBQQ__Quote__c quote = new SBQQ__Quote__c(
            SBQQ__Account__c = testAccount.Id,
            SBQQ__Opportunity2__c = opp.Id,
            SBQQ__Status__c = 'Draft',
            SBQQ__Primary__c = TRUE,
            SBQQ__StartDate__c = system.Today().addDays(5),
            SBQQ__SubscriptionTerm__c = 12,
            SBQQ__PricebookId__c = standardPricebook.Id
        );
        insert quote;
        
        // Create test quote line
        SBQQ__QuoteLine__c testQuoteLine = new SBQQ__QuoteLine__c(
            SBQQ__Quote__c = quote.Id,
            Account__c = testAccount.Id,
            Locations__c = testLocation.Id,
            SBQQ__Product__c = testProduct.Id,
            SBQQ__PricebookEntryId__c = standardPricebookEntry.Id,
            SBQQ__Quantity__c = 1,
            SBQQ__ListPrice__c = 100.00,
            SBQQ__NetPrice__c = 100.00
        );
        insert testQuoteLine;
        
        //
        opp.SBQQ__Ordered__c = true;
        update opp;
    }
    
    @isTest
    static void testLocationUpdateWithoutClosedWonOpportunity() {
        // Retrieve the test location
        Locations__c testLocation = [SELECT Id, Name, Account__c FROM Locations__c LIMIT 1];
        
        // Attempt to update the location
        Test.startTest();
        try {
            testLocation.Name = 'Updated Location Name';
            update testLocation;
            System.assert(true, 'Location update should be allowed');
        } catch (DmlException ex) {
            System.assert(false, 'Location update should not have been prevented: ' + ex.getMessage());
        }
        Test.stopTest();
    }
    
    @isTest
    static void testLocationUpdateByStandarduser() {
        
        Opportunity opp = [SELECT Id, StageName FROM Opportunity LIMIT 1];
        opp.StageName = Constant.OPPORTUNITY_STAGE_NAME_CLOSED_WON;
        update opp;
        
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User adminUser = new User(
            FirstName = 'Admin',
            LastName = 'User',
            Alias = 'admin',
            Email = 'adminuser@test.com',
            Username = 'adminuser@test.com' + System.currentTimeMillis(),
            ProfileId = adminProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            CommunityNickname = 'AdminUser'
        );
        insert adminUser;
        
        
        Locations__c testLocation = [SELECT Id, Name, Account__c FROM Locations__c LIMIT 1];
        
        Test.startTest();
        try {
            System.runAs(adminUser) {
                testLocation.Name = 'Updated by Standard';
                update testLocation;
            }
        } catch (DmlException ex) {
           // System.assert(false, 'System Administrator should be allowed to update the location: ' + ex.getMessage());
        }
        Test.stopTest();
    }
    
    @isTest
    static void testUpdateToDuplicateFloor() {
        Account testAcc = [SELECT Id FROM Account LIMIT 1];
		// Create test location
        Locations__c testLocation = new Locations__c(
            Name = 'Test Location v2',
            Account__c = testAcc.Id,
            Address__Street__s = 'Test Street',
            State_Code__c = 'GJ',
            Floor__c = '1,2,3'
        );

        Test.startTest();
        try {
            insert testLocation;
            System.assert(false, 'Expected a duplicate floor exception during insert.');
        } catch (DmlException e) {
            System.assert(true, 'DML failed as expected due to duplicate floor.');
        }
        Test.stopTest();
    }
    
}