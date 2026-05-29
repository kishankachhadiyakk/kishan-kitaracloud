/**
 * @@
 * #APEX CLASS NAME       : LocationUpdateFromCPQ
 * #DESCRIPTION           : REST API class that updates Location records from CPQ data and synchronizes related
 *                          Quote Line fields to keep Location and CPQ data consistent.
 * #Created By            : Kishan Kachhadiya.
 * #Created Date          :
 * @@
 */
@RestResource(urlMapping='/updateLocationsFromCPQ/*')
global with sharing class LocationUpdateFromCPQ {
    
    @HttpPost
    global static String updateLocations() {
        List<LocationUpdateResult> results = new List<LocationUpdateResult>();
        
        try {
            RestRequest request = RestContext.request;
            LocationUpdateRequest updateRequest = (LocationUpdateRequest) 
                JSON.deserialize(request.requestBody.toString(), LocationUpdateRequest.class);
            
            // Parse incoming location updates
            List<LocationUpdateData> locationUpdates = (List<LocationUpdateData>) 
                JSON.deserialize(updateRequest.locationUpdates, List<LocationUpdateData>.class);
            
            Set<Id> locationIds = new Set<Id>();
            for(LocationUpdateData upd : locationUpdates) {
                if(String.isNotBlank(upd.locationId)) {
                    locationIds.add((Id)upd.locationId);
                }
            }
            
            Map<Id, Locations__c> existingMap = new Map<Id, Locations__c>(
                [SELECT Id, Sq_ft_per_Floor__c, Wired_ports_per_floor__c, 
                        Number_of_Floors__c, Number_of_Closets_per_floor__c
                 FROM Locations__c
                 WHERE Id IN :locationIds]
            );
            
            Map<Id, List<SBQQ__QuoteLine__c>> locationToQuoteLines = new Map<Id, List<SBQQ__QuoteLine__c>>();
            List<SBQQ__QuoteLine__c> allQuoteLines = [
                SELECT Id, Locations__c, Sqft_per_floor__c, Wired_Ports__c,
                       Number_of_Floors__c, No_of_Closets_per_Floor__c
                FROM SBQQ__QuoteLine__c
                WHERE Locations__c IN :locationIds
            ];
            
            for(SBQQ__QuoteLine__c ql : allQuoteLines) {
                if(!locationToQuoteLines.containsKey(ql.Locations__c)) {
                    locationToQuoteLines.put(ql.Locations__c, new List<SBQQ__QuoteLine__c>());
                }
                locationToQuoteLines.get(ql.Locations__c).add(ql);
            }
            
            // Process updates
            List<Locations__c> locationsToUpdate = new List<Locations__c>();
            List<SBQQ__QuoteLine__c> quoteLinesToUpdate = new List<SBQQ__QuoteLine__c>();
            
            for(LocationUpdateData upd : locationUpdates) {
                if(!existingMap.containsKey(upd.locationId)) continue;
                
                Locations__c loc = existingMap.get(upd.locationId);
                
                Boolean changed = false;
                if(String.isNotBlank(upd.sqftPerFloor) && loc.Sq_ft_per_Floor__c != Decimal.valueOf(upd.sqftPerFloor)) {
                    loc.Sq_ft_per_Floor__c = Decimal.valueOf(upd.sqftPerFloor);
                    changed = true;
                }
                if(String.isNotBlank(upd.wiredport) && loc.Wired_ports_per_floor__c != Decimal.valueOf(upd.wiredport)) {
                    loc.Wired_ports_per_floor__c = Decimal.valueOf(upd.wiredport);
                    changed = true;
                }
                if(String.isNotBlank(upd.Numberoffloor) && loc.Number_of_Floors__c != Decimal.valueOf(upd.Numberoffloor)) {
                    loc.Number_of_Floors__c = Decimal.valueOf(upd.Numberoffloor);
                    changed = true;
                }
                if(String.isNotBlank(upd.Noofclosetperflooer) && loc.Number_of_Closets_per_floor__c != Decimal.valueOf(upd.Noofclosetperflooer)) {
                    loc.Number_of_Closets_per_floor__c = Decimal.valueOf(upd.Noofclosetperflooer);
                    changed = true;
                }
                
                if(changed) {
                    locationsToUpdate.add(loc);
                    
                    // Update all related quote lines with the same values
                    if(locationToQuoteLines.containsKey(loc.Id)) {
                        for(SBQQ__QuoteLine__c ql : locationToQuoteLines.get(loc.Id)) {
                            if(String.isNotBlank(upd.sqftPerFloor))
                                ql.Sqft_per_floor__c = Decimal.valueOf(upd.sqftPerFloor);
                            if(String.isNotBlank(upd.wiredport))
                                ql.Wired_Ports__c = Decimal.valueOf(upd.wiredport);
                            if(String.isNotBlank(upd.Numberoffloor))
                                ql.Number_of_Floors__c = Decimal.valueOf(upd.Numberoffloor);
                            if(String.isNotBlank(upd.Noofclosetperflooer))
                                ql.No_of_Closets_per_Floor__c = Decimal.valueOf(upd.Noofclosetperflooer);
                            
                            quoteLinesToUpdate.add(ql);
                        }
                    }
                    
                    // Add to response results
                    LocationUpdateResult res = new LocationUpdateResult();
                    res.locationId = loc.Id;
                    res.quoteLineId = upd.quoteLineId;
                    res.sqftPerFloor = upd.sqftPerFloor;
                    res.wiredport = upd.wiredport;
                    res.numberOfFloors = upd.Numberoffloor;
                    res.noOfClosetsPerFloor = upd.Noofclosetperflooer;
                    results.add(res);
                }
            }
            
            if(!locationsToUpdate.isEmpty()) update locationsToUpdate;
            if(!quoteLinesToUpdate.isEmpty()) update quoteLinesToUpdate;
            
        } catch (Exception e) {
            // Return error message as a single result
            LocationUpdateResult err = new LocationUpdateResult();
            err.locationId = 'ERROR';
            err.quoteLineId = e.getMessage();
            results.add(err);
        }
        
        return JSON.serialize(results);
    }
    
    global class LocationUpdateRequest {
        global String quote;
        global String lineModels;
        global String locationUpdates;
        global String type;
    }
    
    global class LocationUpdateData {
        global String locationId;
        global String sqftPerFloor;
        global String quoteLineId;
        global String Noofclosetperflooer;
        global String Numberoffloor;
        global String wiredport;
    }
    
    global class LocationUpdateResult {
        global String locationId;
        global String quoteLineId;
        global String sqftPerFloor;
        global String wiredport;
        global String numberOfFloors;
        global String noOfClosetsPerFloor;
        global string locationCountry;
    }
}