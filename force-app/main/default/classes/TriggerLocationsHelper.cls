/**@@
#TRIGGER NAME          :    LocationsTrigger
#HANDLER CLASS NAME    :    TriggerLocationsHandler
#HELPER CLASS NAME     :    TriggerLocationsHelper
#TEST CLASS			   :	LocationsTriggerTest
#DESCRIPTION           :    Do not allow User to update the Location, If Parent Account has Closed won Opportunity and Order Created.  
@@**/
public class TriggerLocationsHelper {
    /**
    * METHOD NAME     : validateLocationEdit
    * DESCRIPTION     : Validates whether updates to Location__c records are allowed 
    *                   based on business rules.
    * PARAMETERS      : 
    *   - newLocations (List<Locations__c>) : List of new Location records being updated.
    *   - oldLocations (Map<Id, Locations__c>) : Map of old Location records being updated.
    */
    public static void validateLocationEdit(List<Locations__c> newLocations, Map<Id, Locations__c> oldLocations) {
        try {
            String currentUserProfileName = [SELECT Name FROM Profile WHERE Id = :UserInfo.getProfileId()].Name;
            if(currentUserProfileName == 'System Administrator'){
               return; 
            }
            
            Set<Id> locationIds = new Set<Id>();
            Set<Id> accountIds = new Set<Id>();
            for (Locations__c loc : newLocations) {
                locationIds.add(loc.Id);
                if (loc.Account__c != null) {
                    accountIds.add(loc.Account__c);
                }
            }
            
            // Step 1: Query Closed Won Opportunities with orders
            String closedWonStage = Constant.OPPORTUNITY_STAGE_NAME_CLOSED_WON;
            if (!accountIds.isEmpty()) {
                List<SBQQ__QuoteLine__c> associatedQuoteLines = [
                    SELECT Id, 
                           SBQQ__Quote__r.SBQQ__Opportunity2__r.AccountId, 
                           SBQQ__Quote__r.SBQQ__Opportunity2__r.StageName,
                           SBQQ__Quote__r.SBQQ__Opportunity2__r.SBQQ__Ordered__c,
                           Locations__c
                    FROM SBQQ__QuoteLine__c
                    WHERE Locations__c IN :locationIds
                ];
                
                Set<Id> restrictedLocationIds = new Set<Id>();
                if (!associatedQuoteLines.isEmpty()) {
                    for (SBQQ__QuoteLine__c quoteLine : associatedQuoteLines) {
                        system.debug('stage=='+quoteLine.Locations__c);
                        if (quoteLine.SBQQ__Quote__r.SBQQ__Opportunity2__r.StageName == closedWonStage
                            && quoteLine.SBQQ__Quote__r.SBQQ__Opportunity2__r.SBQQ__Ordered__c) { 
                            restrictedLocationIds.add(quoteLine.Locations__c);
                        }
                    }
                    
                    for (Locations__c newLoc : newLocations) {
                        Locations__c oldLoc = oldLocations.get(newLoc.Id);
                        
                        if (restrictedLocationIds.contains(newLoc.Id)) {
                            newLoc.addError('Location cannot be modified as it is associated with a Closed Won Opportunity and generated order.');
                        }
                    }
                }
            }
        } catch (Exception ex) {
            NileException.logException(ex);
        }
    }//END of Method - validateLocationEdit
    
    /**
    * METHOD NAME     : checkDuplicateFloors
    * DESCRIPTION     : Validates Floors value Exist in Existing Records Location__c 
    * PARAMETERS      : 
    *   - newLocations (List<Locations__c>) : List of new Location records being updated.
    */
    public static void checkDuplicateFloors(List<Locations__c> newLocations) {
        try{
            List<Locations__c> validNewLocs = new List<Locations__c>();
            
            for (Locations__c loc : newLocations) {
                if (String.isNotBlank(loc.Floor__c) && loc.Floor__c.toLowerCase() != 'all') {
                    validNewLocs.add(loc);
                }
            }
            
            if (validNewLocs.isEmpty()) return;
            
            Set<String> streets = new Set<String>();
            Set<String> states = new Set<String>();
            Set<Id> accountIds = new Set<Id>();
            
            for (Locations__c loc : validNewLocs) {
                streets.add(loc.Address__Street__s);
                states.add(loc.State_Code__c);
                if (loc.Account__c != null) accountIds.add(loc.Account__c);
            }
            
            List<Locations__c> existing = [
                SELECT Id, Account__c, Address__Street__s, State_Code__c, Floor__c
                FROM Locations__c
                WHERE Address__Street__s IN :streets
                AND State_Code__c IN :states
                AND Account__c IN :accountIds
            ];
            
            for (Locations__c newLoc : validNewLocs) {
                if (String.isBlank(newLoc.Floor__c) || newLoc.Floor__c.toLowerCase() == 'all') continue;
                
                Set<String> newFloors = new Set<String>();
                for (String f : newLoc.Floor__c.split(',')) {
                    newFloors.add(f.trim());
                }
                
                for (Locations__c existingLoc : existing) {
                    if (existingLoc.Id == newLoc.Id) continue;
                    
                    if (
                        existingLoc.Account__c == newLoc.Account__c &&
                        existingLoc.Address__Street__s == newLoc.Address__Street__s &&
                        existingLoc.State_Code__c == newLoc.State_Code__c &&
                        String.isNotBlank(existingLoc.Floor__c) &&
                        existingLoc.Floor__c.toLowerCase() != 'all'
                    ) {
                        Set<String> existingFloors = new Set<String>();
                        for (String ef : existingLoc.Floor__c.split(',')) {
                            existingFloors.add(ef.trim());
                        }
                        
                        for (String f : newFloors) {
                            if (existingFloors.contains(f)) {
                                newLoc.addError('Duplicate floor "' + f + '" already exists for same Account, Street, and State.');
                                break;
                            }
                        }
                    }
                }
            }
        } catch (Exception ex) {
            NileException.logException(ex);
        }
    }//END of Method - checkDuplicateFloors
}// END of Class -Trigger_Locations_Helper