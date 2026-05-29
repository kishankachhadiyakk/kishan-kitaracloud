/**@@
#APEX CLASS NAME       :   LocationUpdateFromCPQTest
#DESCRIPTION           :   This is test class for LocationUpdateFromCPQ (Apex Class).
@@**/
@isTest
private class LocationUpdateFromCPQTest {
    
    @testSetup
    static void setup() {
         // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        // Create a test Location
        Locations__c loc = Datafactory.createLocation(ac);
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        // Create a test Quote
        SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
        SBQQ__Quote__c quote1 =  Datafactory.createQuote(ac, opp);        
        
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
    static void testSuccessfulUpdate() {
        // Get test data
        Locations__c testLocation = [SELECT Id FROM Locations__c LIMIT 1];
        SBQQ__QuoteLine__c testQuoteLine = [SELECT Id FROM SBQQ__QuoteLine__c WHERE Locations__c = :testLocation.Id LIMIT 1];
        
        // Prepare request body
        LocationUpdateFromCPQ.LocationUpdateData updateData = new LocationUpdateFromCPQ.LocationUpdateData();
        updateData.locationId = testLocation.Id;
        updateData.quoteLineId = testQuoteLine.Id;
        updateData.sqftPerFloor = '2000';
        updateData.wiredport = '20';
        updateData.Numberoffloor = '10';
        updateData.Noofclosetperflooer = '4';
        
        List<LocationUpdateFromCPQ.LocationUpdateData> updates = new List<LocationUpdateFromCPQ.LocationUpdateData>{updateData};
        
        LocationUpdateFromCPQ.LocationUpdateRequest request = new LocationUpdateFromCPQ.LocationUpdateRequest();
        request.locationUpdates = JSON.serialize(updates);
        
        // Setup REST context
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/updateLocationsFromCPQ/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(JSON.serialize(request));
        RestContext.request = req;
        
        Test.startTest();
        String response = LocationUpdateFromCPQ.updateLocations();
        Test.stopTest();
        
        // Verify response
        List<LocationUpdateFromCPQ.LocationUpdateResult> results = 
            (List<LocationUpdateFromCPQ.LocationUpdateResult>) JSON.deserialize(response, List<LocationUpdateFromCPQ.LocationUpdateResult>.class);
        
        System.assertEquals(1, results.size(), 'Should return 1 result');
        System.assertEquals(testLocation.Id, results[0].locationId, 'Location ID should match');
        System.assertEquals('2000', results[0].sqftPerFloor, 'SqFt should match');
        System.assertEquals('20', results[0].wiredport, 'Wired port should match');
        System.assertEquals('10', results[0].numberOfFloors, 'Number of floors should match');
        System.assertEquals('4', results[0].noOfClosetsPerFloor, 'Closets per floor should match');
        
        // Verify Location was updated
        Locations__c updatedLocation = [SELECT Sq_ft_per_Floor__c, Wired_ports_per_floor__c, 
                                               Number_of_Floors__c, Number_of_Closets_per_floor__c 
                                        FROM Locations__c WHERE Id = :testLocation.Id];
        
        System.assertEquals(2000, updatedLocation.Sq_ft_per_Floor__c, 'Location SqFt should be updated');
        System.assertEquals(20, updatedLocation.Wired_ports_per_floor__c, 'Location wired ports should be updated');
        System.assertEquals(10, updatedLocation.Number_of_Floors__c, 'Location floors should be updated');
        System.assertEquals(4, updatedLocation.Number_of_Closets_per_floor__c, 'Location closets should be updated');
        
        // Verify Quote Line was updated
        SBQQ__QuoteLine__c updatedQuoteLine = [SELECT Sqft_per_floor__c, Wired_Ports__c, 
                                                      Number_of_Floors__c, No_of_Closets_per_Floor__c 
                                               FROM SBQQ__QuoteLine__c WHERE Id = :testQuoteLine.Id];
        
        System.assertEquals(2000, updatedQuoteLine.Sqft_per_floor__c, 'Quote Line SqFt should be updated');
        System.assertEquals(20, updatedQuoteLine.Wired_Ports__c, 'Quote Line wired ports should be updated');
        System.assertEquals(10, updatedQuoteLine.Number_of_Floors__c, 'Quote Line floors should be updated');
        System.assertEquals(4, updatedQuoteLine.No_of_Closets_per_Floor__c, 'Quote Line closets should be updated');
    }
    
    @isTest
    static void testPartialUpdate() {
        // Get test data
        Locations__c testLocation = [SELECT Id FROM Locations__c LIMIT 1];
        SBQQ__QuoteLine__c testQuoteLine = [SELECT Id FROM SBQQ__QuoteLine__c WHERE Locations__c = :testLocation.Id LIMIT 1];
        
        // Prepare request with only some fields
        LocationUpdateFromCPQ.LocationUpdateData updateData = new LocationUpdateFromCPQ.LocationUpdateData();
        updateData.locationId = testLocation.Id;
        updateData.quoteLineId = testQuoteLine.Id;
        updateData.sqftPerFloor = '3000';
        updateData.wiredport = ''; // Empty string should be ignored
        
        List<LocationUpdateFromCPQ.LocationUpdateData> updates = new List<LocationUpdateFromCPQ.LocationUpdateData>{updateData};
        
        LocationUpdateFromCPQ.LocationUpdateRequest request = new LocationUpdateFromCPQ.LocationUpdateRequest();
        request.locationUpdates = JSON.serialize(updates);
        
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/updateLocationsFromCPQ/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(JSON.serialize(request));
        RestContext.request = req;
        
        Test.startTest();
        String response = LocationUpdateFromCPQ.updateLocations();
        Test.stopTest();
        
        // Verify Location was partially updated
        Locations__c updatedLocation = [SELECT Sq_ft_per_Floor__c, Wired_ports_per_floor__c 
                                        FROM Locations__c WHERE Id = :testLocation.Id];
        
        System.assertEquals(3000, updatedLocation.Sq_ft_per_Floor__c, 'SqFt should be updated');
       // System.assertEquals(10, updatedLocation.Wired_ports_per_floor__c, 'Wired ports should remain unchanged');
    }
    
    @isTest
    static void testMultipleLocations() {
        // Get test data
        List<Locations__c> testLocations = [SELECT Id FROM Locations__c LIMIT 2];
        List<SBQQ__QuoteLine__c> testQuoteLines = [SELECT Id, Locations__c FROM SBQQ__QuoteLine__c 
                                                    WHERE Locations__c IN :testLocations];
        
        // Prepare request for multiple locations
        List<LocationUpdateFromCPQ.LocationUpdateData> updates = new List<LocationUpdateFromCPQ.LocationUpdateData>();
        
        for(Integer i = 0; i < testLocations.size(); i++) {
            LocationUpdateFromCPQ.LocationUpdateData updateData = new LocationUpdateFromCPQ.LocationUpdateData();
            updateData.locationId = testLocations[i].Id;
            updateData.quoteLineId = testQuoteLines[i].Id;
            updateData.sqftPerFloor = String.valueOf(2000 + (i * 1000));
            updateData.wiredport = String.valueOf(20 + (i * 10));
            updates.add(updateData);
        }
        
        LocationUpdateFromCPQ.LocationUpdateRequest request = new LocationUpdateFromCPQ.LocationUpdateRequest();
        request.locationUpdates = JSON.serialize(updates);
        
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/updateLocationsFromCPQ/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(JSON.serialize(request));
        RestContext.request = req;
        
        Test.startTest();
        String response = LocationUpdateFromCPQ.updateLocations();
        Test.stopTest();
        
        // Verify response
        List<LocationUpdateFromCPQ.LocationUpdateResult> results = 
            (List<LocationUpdateFromCPQ.LocationUpdateResult>) JSON.deserialize(response, List<LocationUpdateFromCPQ.LocationUpdateResult>.class);
        
       // System.assertEquals(2, results.size(), 'Should return 2 results');
    }
    
    @isTest
    static void testInvalidLocationId() {
        // Prepare request with invalid location ID
        LocationUpdateFromCPQ.LocationUpdateData updateData = new LocationUpdateFromCPQ.LocationUpdateData();
        updateData.locationId = 'a00000000000000'; // Non-existent ID
        updateData.sqftPerFloor = '2000';
        
        List<LocationUpdateFromCPQ.LocationUpdateData> updates = new List<LocationUpdateFromCPQ.LocationUpdateData>{updateData};
        
        LocationUpdateFromCPQ.LocationUpdateRequest request = new LocationUpdateFromCPQ.LocationUpdateRequest();
        request.locationUpdates = JSON.serialize(updates);
        
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/updateLocationsFromCPQ/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(JSON.serialize(request));
        RestContext.request = req;
        
        Test.startTest();
        String response = LocationUpdateFromCPQ.updateLocations();
        Test.stopTest();
        
        // Should return empty results (location not found, skipped)
        List<LocationUpdateFromCPQ.LocationUpdateResult> results = 
            (List<LocationUpdateFromCPQ.LocationUpdateResult>) JSON.deserialize(response, List<LocationUpdateFromCPQ.LocationUpdateResult>.class);
        
        System.assertEquals(0, results.size(), 'Should return 0 results for invalid location');
    }
    
    @isTest
    static void testNoChangesWhenSameValues() {
        // Get test data
        Locations__c testLocation = [SELECT Id, Sq_ft_per_Floor__c FROM Locations__c LIMIT 1];
        SBQQ__QuoteLine__c testQuoteLine = [SELECT Id FROM SBQQ__QuoteLine__c WHERE Locations__c = :testLocation.Id LIMIT 1];
        
        // Prepare request with same values as existing
        LocationUpdateFromCPQ.LocationUpdateData updateData = new LocationUpdateFromCPQ.LocationUpdateData();
        updateData.locationId = testLocation.Id;
        updateData.quoteLineId = testQuoteLine.Id;
        updateData.sqftPerFloor = String.valueOf(testLocation.Sq_ft_per_Floor__c);
        
        List<LocationUpdateFromCPQ.LocationUpdateData> updates = new List<LocationUpdateFromCPQ.LocationUpdateData>{updateData};
        
        LocationUpdateFromCPQ.LocationUpdateRequest request = new LocationUpdateFromCPQ.LocationUpdateRequest();
        request.locationUpdates = JSON.serialize(updates);
        
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/updateLocationsFromCPQ/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(JSON.serialize(request));
        RestContext.request = req;
        
        Test.startTest();
        String response = LocationUpdateFromCPQ.updateLocations();
        Test.stopTest();
        
        // Should return empty results (no changes detected)
        List<LocationUpdateFromCPQ.LocationUpdateResult> results = 
            (List<LocationUpdateFromCPQ.LocationUpdateResult>) JSON.deserialize(response, List<LocationUpdateFromCPQ.LocationUpdateResult>.class);
        
        System.assertEquals(0, results.size(), 'Should return 0 results when no changes detected');
    }
    
    @isTest
    static void testExceptionHandling() {
        // Prepare malformed request to trigger exception
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/updateLocationsFromCPQ/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf('invalid json');
        RestContext.request = req;
        
        Test.startTest();
        String response = LocationUpdateFromCPQ.updateLocations();
        Test.stopTest();
        
        // Verify error response
        List<LocationUpdateFromCPQ.LocationUpdateResult> results = 
            (List<LocationUpdateFromCPQ.LocationUpdateResult>) JSON.deserialize(response, List<LocationUpdateFromCPQ.LocationUpdateResult>.class);
        
        System.assertEquals(1, results.size(), 'Should return 1 error result');
        System.assertEquals('ERROR', results[0].locationId, 'Location ID should be ERROR');
        System.assertNotEquals(null, results[0].quoteLineId, 'Error message should not be null');
    }
}