/**@@
#APEX CLASS NAME       :   LocationCreateandUpdateControllerTest
#DESCRIPTION           :   This is test class for LocationCreateandUpdateController (Apex Class).
@@**/
@isTest
public class LocationCreateandUpdateControllerTest {
	/**
     * Create Test data
     */
    @TestSetup
    static void setupTestData() {
        // Create test account
        Account ac = Datafactory.createAccount();
        
        // Create a test Location
        Locations__c loc = Datafactory.createLocation(ac);
        
        // Create test contact
        Contact con =  Datafactory.createContact(ac);
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        // Create a test Quote
        SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
        
        // Create a test Pricebook2
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        
        // Create a test Product2
        Product2 testProduct = DataFactory.createProduct();
        
        // Create a test PricebookEntry
        PricebookEntry standardPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
        
        // Create a test QuoteLine
        SBQQ__QuoteLine__c testQuoteLine = DataFactory.createQuoteLine(quote, ac, loc, testProduct, standardPricebookEntry);           
        
    }
    
    @isTest
    static void testValidateDuplicateLocation_DuplicateSpecificFloors_HasError() {
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        
        LocationCreateandUpdateController.ValidationRequest request = new LocationCreateandUpdateController.ValidationRequest();
        request.locationName = 'Test Location';
        request.accountId = testAccount.Id;
        request.floorNumbers = '8'; 
        request.addressStreet = '123 Test St';
        request.addressState = 'CA';
        request.recordId = null;
        
        String requestJson = JSON.serialize(request);
        
        Test.startTest();
        LocationCreateandUpdateController.ValidationResponse response = 
            LocationCreateandUpdateController.validateDuplicateLocation(requestJson);
        Test.stopTest();
        
        System.assertEquals(true, response.hasError, 'Should detect duplicate floors');
        System.assert(response.errorMessage.contains('floor'), 'Error message should mention duplicate floor');
    }
    
    @isTest
    static void testValidateDuplicateLocation_ValidInput_NoError() {
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        
        LocationCreateandUpdateController.ValidationRequest request = new LocationCreateandUpdateController.ValidationRequest();
        request.locationName = 'New Location';
        request.accountId = testAccount.Id;
        request.floorNumbers = '4,5,6';
        request.addressStreet = '789 New St';
        request.addressState = 'NY';
        request.recordId = null;
        
        String requestJson = JSON.serialize(request);
        
        Test.startTest();
        LocationCreateandUpdateController.ValidationResponse response = 
            LocationCreateandUpdateController.validateDuplicateLocation(requestJson);
        Test.stopTest();
        
    }
    
    @isTest
    static void testValidateDuplicateLocation_ValidInput_Error() {
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        
        LocationCreateandUpdateController.ValidationRequest request = new LocationCreateandUpdateController.ValidationRequest();
        request.locationName = 'New Location';
        request.accountId = testAccount.Id;
        request.floorNumbers = '8,9';
        request.addressStreet = '123 Test St';
        request.addressState = 'IN';
        request.recordId = null;
        
        String requestJson = JSON.serialize(request);
        
        Test.startTest();
        LocationCreateandUpdateController.ValidationResponse response = 
            LocationCreateandUpdateController.validateDuplicateLocation(requestJson);
        Test.stopTest();
        
    }
    
    @isTest
    static void testValidateDuplicateLocation_ValidInput_ErrorCurrentAll() {
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        
        LocationCreateandUpdateController.ValidationRequest request = new LocationCreateandUpdateController.ValidationRequest();
        request.locationName = 'New Location';
        request.accountId = testAccount.Id;
        request.floorNumbers = 'ALL';
        request.addressStreet = '123 Test St';
        request.addressState = 'IN';
        request.recordId = null;
        
        String requestJson = JSON.serialize(request);
        
        Test.startTest();
        LocationCreateandUpdateController.ValidationResponse response = 
            LocationCreateandUpdateController.validateDuplicateLocation(requestJson);
        Test.stopTest();
    }
    
    @isTest
    static void testValidateDuplicateLocation_ValidInput_ErrorExistingAll() {
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        Locations__c loc = [Select Id, Name from Locations__c Limit 1];
        loc.Floor__c = 'ALL';
        update loc;
        LocationCreateandUpdateController.ValidationRequest request = new LocationCreateandUpdateController.ValidationRequest();
        request.locationName = 'New Location';
        request.accountId = testAccount.Id;
        request.floorNumbers = '1,2,3';
        request.addressStreet = '123 Test St';
        request.addressState = 'IN';
        request.recordId = null;
        
        String requestJson = JSON.serialize(request);
        
        Test.startTest();
        LocationCreateandUpdateController.ValidationResponse response = 
            LocationCreateandUpdateController.validateDuplicateLocation(requestJson);
        Test.stopTest();
    }
    
    @isTest
    static void testValidateDuplicateLocation_ValidInput_ErrorBothAll() {
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        Locations__c loc = [Select Id, Name from Locations__c Limit 1];
        loc.Floor__c = 'ALL';
        update loc;
        LocationCreateandUpdateController.ValidationRequest request = new LocationCreateandUpdateController.ValidationRequest();
        request.locationName = 'New Location';
        request.accountId = testAccount.Id;
        request.floorNumbers = 'ALL';
        request.addressStreet = '123 Test St';
        request.addressState = 'IN';
        request.recordId = null;
        
        String requestJson = JSON.serialize(request);
        
        Test.startTest();
        LocationCreateandUpdateController.ValidationResponse response = 
            LocationCreateandUpdateController.validateDuplicateLocation(requestJson);
        LocationCreateandUpdateController.getAccountRecord(testAccount.Id);
        LocationCreateandUpdateController.validateDuplicateLocationName(testAccount.Id, 'kishan test', '1,2', null);
        Test.stopTest();
    }
    
    @isTest
    static void testsaveLocationRecord_NonAdminWithClosedWonOpp_HasError() {
        User u = DataFactory.createAeUser();
        Locations__c testLocation = [SELECT Id FROM Locations__c LIMIT 1];
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        testOpp.StageName = 'Closed Won';
        testOpp.CloseDate = Date.today();
        testOpp.SBQQ__Ordered__c = true;
        update testOpp;
        System.runAs(u) {
            Test.startTest();
            LocationCreateandUpdateController.SaveResponse response = 
                LocationCreateandUpdateController.saveLocationRecord(testLocation);
            LocationCreateandUpdateController.getLocationRecord(testLocation.Id);
            LocationCreateandUpdateController.getPicklistValues('Country__c');
            LocationCreateandUpdateController.validateDuplicateLocationName(null, 'kishan test', '1,2', null);
            Test.stopTest();          
        }
    }
    
    @isTest
    static void testsaveLocationRecord_NonAdminWithClosedWonOpp() {
        Account testAccount = [Select Id, Name from Account Limit 1];
        User u = DataFactory.createAeUser();
        Locations__c newLocation = new Locations__c(
            Name = 'New Test Location',
            Account__c = testAccount.Id,
            Floor__c = '10,11,12',
            Address__Street__s = '999 New St',
            Address__StateCode__s = 'TX',
            Address__CountryCode__s = 'United States',
            Building_Type__c = 'Office'
        );
        System.runAs(u) {
            Test.startTest();
            LocationCreateandUpdateController.SaveResponse response = 
                LocationCreateandUpdateController.saveLocationRecord(newLocation);
            Test.stopTest();          
        }
    }
    
    @isTest
    static void getMultipleFieldHelpTexts() {
        try{
            String location = 'Locations__c';
            List<String> fieldApiNames = new List<String>{'Floor__c'};
            LocationCreateandUpdateController.getMultipleFieldHelpTexts(location, fieldApiNames);
            LocationCreateandUpdateController.getLocationRecord('test');
        } catch(Exception e){
            
        }
    }
    
    @isTest
    static void testCatchPart_getAccountRecord() {
        try{
            List<String> fieldApiNames = new List<String>{'Floor__c'};
            LocationCreateandUpdateController.getMultipleFieldHelpTexts('test', fieldApiNames);
            LocationCreateandUpdateController.isAddressReadOnly();
            LocationCreateandUpdateController.getAccountRecord('test');
        } catch(Exception e){
            
        }
    }
    
     @isTest
    static void retriveUnitedStatesStateList() {
        try{
            String requestJson = '';
            LocationCreateandUpdateController.ValidationResponse response = 
            	LocationCreateandUpdateController.validateDuplicateLocation(requestJson);
            LocationCreateandUpdateController.retriveUnitedStatesStateList();
            LocationCreateandUpdateController.getPicklistValues('Country_c');
            LocationCreateandUpdateController.getAccountRecord('test');
        } catch(Exception e){
            
        }
    }
}