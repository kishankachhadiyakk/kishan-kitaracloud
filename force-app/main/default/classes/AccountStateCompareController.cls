/**@@
#APEX CLASS NAME  : AccountStateCompareController
#DESCRIPTION      : This Apex class used to Compare Records with Territory Assignment
@@**/
public with sharing class AccountStateCompareController {
    /**@@
#Method Name   : searchMismatchedAccounts
#DESCRIPTION   : This method is used to get Mismatched Accounts
#Paramaters    : billingCountry (String), accountType (String), startDate (String), endDate (String)
#Return Type   : Map<String, Object> 
@@**/
    @AuraEnabled
    public static Map<String, Object> searchMismatchedAccounts(String billingCountry, String accountType, String startDate, String endDate, Boolean onlyActiveUsers, String selectedAE, String selectedSA, String selectedISR, String selectedOwner) {
        try{
            // Default values if not provided
            billingCountry = String.isNotBlank(billingCountry) ? billingCountry : 'United States';
            
            // Build the query with conditions
            String query = 'SELECT Id, Name, CreatedDate, Zip_Code_Split__c, BillingState, BillingCountry, BillingPostalCode, Type, AE_2__c, SA__c, ADR__c, OwnerId, Owner.Name, ADR_Name__c, AE_2_Name__c, SA_Name__c FROM Account WHERE BillingCountry = :billingCountry';
            
            // List to store conditions
            List<String> conditions = new List<String>();
            
            // Add account type filter if provided
            if (String.isNotBlank(accountType)) {
                conditions.add('Type = :accountType');
            }
            
            // If only start date is provided
            if(String.isNotBlank(startDate)) {
                Date startDateValue = Date.valueOf(startDate);
                conditions.add('CreatedDate >= :startDateValue');
            }
            // If only end date is provided
            if(String.isNotBlank(endDate)) {
                Date endDateValue = Date.valueOf(endDate);
                // Add one day to include records created on the end date
                endDateValue = endDateValue.addDays(1);
                conditions.add('CreatedDate < :endDateValue');
            }
            
            if (String.isNotBlank(selectedAE)) {
                conditions.add('AE_2__c = :selectedAE');
            }
            
            if (String.isNotBlank(selectedSA)) {
                conditions.add('SA__c = :selectedSA');
            }
            
            if (String.isNotBlank(selectedISR)) {
                conditions.add('ADR__c = :selectedISR');
            }
            
            if (String.isNotBlank(selectedOwner)) {
                conditions.add('OwnerId = :selectedOwner');
            }
            
            // Append conditions to the query
            if (!conditions.isEmpty()) {
                query += ' AND ' + String.join(conditions, ' AND ');
            }
            
            // Add ORDER BY clause
            query += ' ORDER BY CreatedDate DESC';
            
            
            // Execute query using Database.query() with bind variables
            List<Account> accountList = Database.query(query);
            
            // Get User Ids for all the territory representatives
            Map<String, Id> userNameToIdMap = new Map<String, Id>();
            Map<Id, Boolean> userActiveMap = new Map<Id, Boolean>();
            for(User u : [SELECT Id, Name, IsActive FROM User]) {
                userNameToIdMap.put(u.Name, u.Id);
                userActiveMap.put(u.Id, u.IsActive);
            }            
            // Get Territory Assignments
            List<Territory_Assignment__c> lstTA = [SELECT Id, State_Province__c, AE__c, SA__c, ADR__c, Country__c, Zip_Code_Split__c FROM Territory_Assignment__c];
            Map<String, Territory_Assignment__c> mapCountryWithTA = new Map<String, Territory_Assignment__c>();
            Map<String, Territory_Assignment__c> mapStateWithTA = new Map<String, Territory_Assignment__c>();
            Map<String, Territory_Assignment__c> mapNj = new Map<String, Territory_Assignment__c>();
            Map<String, Territory_Assignment__c> mapCa = new Map<String, Territory_Assignment__c>();
            
            // Create a map of country to territory assignment
            for(Territory_Assignment__c ta: lstTA) {
                if(String.isNotBlank(ta.Country__c)) {
                    mapCountryWithTA.put(ta.Country__c, ta);
                }
                
                // Create state-level map for US territories
                if(String.isNotBlank(ta.State_Province__c)) {
                    List<String> states = ta.State_Province__c.split(';');
                    for(String state : states) {
                        mapStateWithTA.put(state.trim(), ta);
                    }
                }
                if(String.isNotBlank(ta.State_Province__c) && ta.Zip_Code_Split__c != null) {
                    if(ta.State_Province__c.contains('NJ') && ta.Zip_Code_Split__c != null) {
                        mapNj.put(ta.Zip_Code_Split__c, ta);
                    }
                }
                
                if(String.isNotBlank(ta.State_Province__c) && ta.Zip_Code_Split__c != null) {
                    if(ta.State_Province__c.contains('CA') && ta.Zip_Code_Split__c != null) {
                        mapCa.put(ta.Zip_Code_Split__c, ta);
                    }
                }
            }
            
            // Find mismatched accounts
            List<Account> mismatchedAccounts = new List<Account>();
            Set<Id> mismatchedIds = new Set<Id>();
            
            // Create a map to track state-wise mismatch counts
            Map<String, Map<String, Object>> stateMismatchCounts = new Map<String, Map<String, Object>>();
            
            // Create a map to track state-wise mismatch IDs
            Map<String, Set<Id>> stateMismatchIds = new Map<String, Set<Id>>();
            
            for(Account acc: accountList) {
                if (onlyActiveUsers) {
                    // Check if owner is active
                    if (!userActiveMap.get(acc.OwnerId)) continue;
                    
                    // Check SA user if exists
                    if (acc.SA__c != null && !userActiveMap.get(acc.SA__c)) continue;
                    
                    // Check ADR user if exists
                    if (acc.ADR__c != null && !userActiveMap.get(acc.ADR__c)) continue;
                }
                Boolean isMismatch = false;
                Boolean aeMismatch = false;
                Boolean saMismatch = false;
                Boolean adrMismatch = false;
                
                // Special handling for Saudi Arabia and Japan, dynamically get Territory_Assignment based on Country__c
                if(billingCountry == 'Saudi Arabia') {
                    Territory_Assignment__c ta = mapCountryWithTA.get(billingCountry);
                    
                    // Check for Saudi Arabia - should have a specific AE
                    if (ta != null && ta.AE__c != null && acc.OwnerId != ta.AE__c) {
                        aeMismatch = true;
                        isMismatch = true;
                    }
                }
                else if(billingCountry == 'Japan') {
                    Territory_Assignment__c ta = mapCountryWithTA.get(billingCountry);
                    
                    // Check for Japan - should have specific AE and SA
                    if (ta != null) {
                        if (ta.AE__c != null && acc.OwnerId != ta.AE__c) {
                            aeMismatch = true;
                            isMismatch = true;
                        }
                        if (ta.SA__c != null && acc.SA__c != ta.SA__c) {
                            saMismatch = true;
                            isMismatch = true;
                        }
                    }
                }
                // For MSP accounts, only check owner against Zoe Gum
                // In your searchMismatchedAccounts method, add this before returning the results:
                
                
                // Also, add this debug in your MSP account condition:
                else if(acc.Type == 'MSP Account') {
                    // Get Zoe Gum's ID from the map
                    Id zoeId = null;
                    for(String userName : userNameToIdMap.keySet()) {
                        if(userName == 'Zoe Gum') {
                            zoeId = userNameToIdMap.get(userName);
                            break;
                        }
                    }
                    
                    if(zoeId != null && acc.OwnerId != zoeId) {
                        aeMismatch = true;
                        isMismatch = true;
                    } else {
                        System.debug('No mismatch detected');
                    }
                } 
                // For non-MSP accounts in US, check against territory assignment based on state
                else if(billingCountry == 'United States' && acc.BillingState != null) {
                    Territory_Assignment__c ta = mapStateWithTA.get(acc.BillingState);
                    
                    // Fix NJ logic
                    if(acc.BillingState == 'NJ') {
                        if(acc.BillingPostalCode != null && 
                           (acc.BillingPostalCode.startsWith('070') || acc.BillingPostalCode.startsWith('071') || acc.BillingPostalCode.startsWith('072'))) {
                               ta = mapNj.get('NJ 1');
                           } else {
                               ta = mapNj.get('NJ 2');
                           }
                    }
                    
                    if(acc.BillingState == 'CA') {
                        if(acc.Zip_Code_Split__c != null && acc.Zip_Code_Split__c == 'Northern California') {
                            ta = mapCa.get('Northern California');
                        } else {
                            ta = mapCa.get('Southern California');
                        }
                    }
                    
                    if(ta != null) {
                        // Check for mismatches against expected values
                        if(ta.AE__c != null && acc.OwnerId != ta.AE__c) {
                            aeMismatch = true;
                            isMismatch = true;
                        }
                        if(ta.SA__c != null && acc.SA__c != ta.SA__c) {
                            saMismatch = true;
                            isMismatch = true;
                        }
                        if(ta.ADR__c != null && acc.ADR__c != ta.ADR__c) {
                            adrMismatch = true;
                            isMismatch = true;
                        }
                    }
                }
                
                // Only add to mismatched list if there is actually a mismatch
                if(isMismatch) {
                    mismatchedAccounts.add(acc);
                    mismatchedIds.add(acc.Id);
                    
                    // Update state summary counts
                    String stateKey = acc.BillingState + '_' + acc.BillingCountry;
                    if(!stateMismatchCounts.containsKey(stateKey)) {
                        stateMismatchCounts.put(stateKey, new Map<String, Object>{
                            'BillingState' => acc.BillingState,
                                'BillingCountry' => acc.BillingCountry,
                                'AEMismatchCount' => 0,
                                'SAMismatchCount' => 0,
                                'ADRMismatchCount' => 0,
                                'TotalAccounts' => 0
                                });
                    }
                    
                    // Track IDs per state
                    if(!stateMismatchIds.containsKey(stateKey)) {
                        stateMismatchIds.put(stateKey, new Set<Id>());
                    }
                    stateMismatchIds.get(stateKey).add(acc.Id);
                    
                    Map<String, Object> stateCounts = stateMismatchCounts.get(stateKey);
                    if(aeMismatch) stateCounts.put('AEMismatchCount', (Integer)stateCounts.get('AEMismatchCount') + 1);
                    if(saMismatch) stateCounts.put('SAMismatchCount', (Integer)stateCounts.get('SAMismatchCount') + 1);
                    if(adrMismatch) stateCounts.put('ADRMismatchCount', (Integer)stateCounts.get('ADRMismatchCount') + 1);
                    stateCounts.put('TotalAccounts', (Integer)stateCounts.get('TotalAccounts') + 1);
                }
            }
            
            // Convert state summary map to list for datatable
            List<Map<String, Object>> stateSummaryList = new List<Map<String, Object>>();
            for(String stateKey : stateMismatchCounts.keySet()) {
                Map<String, Object> summaryItem = stateMismatchCounts.get(stateKey);
                // Convert Set<Id> to comma-separated string
                if(stateMismatchIds.containsKey(stateKey)) {
                    String idList = String.join(new List<Id>(stateMismatchIds.get(stateKey)), ',');
                    summaryItem.put('MismatchedIds', idList);
                } else {
                    summaryItem.put('MismatchedIds', '');
                }
                stateSummaryList.add(summaryItem);
            }
            
            // Return results
            Map<String, Object> result = new Map<String, Object>();
            result.put('mismatchedAccounts', mismatchedAccounts);
            result.put('mismatchCount', mismatchedAccounts.size());
            result.put('mismatchedIds', mismatchedIds);
            result.put('stateSummary', stateSummaryList);
            result.put('userIdMap', userNameToIdMap);
            result.put('territoryAssignments', lstTA);
            return result;
        }catch(Exception ex){
            NileException.logException(ex);
            return null;
        } //End of catch
    }
    
    /**@@
#Method Name   : searchMismatchedOpportunities
#DESCRIPTION   : This method is used to get Mismatched Opportunities
#Paramaters    : billingCountryCode (String), startDate (String), endDate (String)
#Return Type   : Map<String, Object> 
@@**/
    @AuraEnabled
    public static Map<String, Object> searchMismatchedOpportunities(String billingCountryCode, String startDate, String endDate, Boolean onlyActiveUsers, String selectedAE, String selectedSA, String selectedCAM, String selectedOwner) {
        try{
            // Build the query with conditions
            String oppType = 'Renewal';
            String usCountry = 'United States';
            String query = 'Select Id,Name,CreatedDate,IsClosed ,Account.Type,Zip_Code_Split__c,AE_2__c,SA__c,SA_Name__c,CAM__c,CAM_Name__c,OwnerId,Owner.Name,Billing_Address__PostalCode__s,Billing_Address__StateCode__s,Billing_Address__CountryCode__s from Opportunity WHERE Bypass_Territory_assignment__c = false AND Billing_Address__CountryCode__s = :billingCountryCode AND Type != :oppType AND IsClosed = false';
            
            // List to store conditions
            List<String> conditions = new List<String>();
            
            // If only start date is provided
            if(String.isNotBlank(startDate)) {
                Date startDateValue = Date.valueOf(startDate);
                conditions.add('CreatedDate >= :startDateValue');
            }
            // If only end date is provided
            if(String.isNotBlank(endDate)) {
                Date endDateValue = Date.valueOf(endDate);
                // Add one day to include records created on the end date
                endDateValue = endDateValue.addDays(1);
                conditions.add('CreatedDate < :endDateValue');
            }
            
            if (String.isNotBlank(selectedAE)) {
                conditions.add('AE_2__c = :selectedAE');
            }
            
            if (String.isNotBlank(selectedSA)) {
                conditions.add('SA__c = :selectedSA');
            }
            
            if (String.isNotBlank(selectedCAM)) {
                conditions.add('CAM__c = :selectedCAM');
            }
            
            if (String.isNotBlank(selectedOwner)) {
                conditions.add('OwnerId = :selectedOwner');
            }
            
            // Append conditions to the query
            if (!conditions.isEmpty()) {
                query += ' AND ' + String.join(conditions, ' AND ');
            }
            
            // Add ORDER BY clause
            query += ' ORDER BY CreatedDate DESC';
            
            // Execute the query
            List<Opportunity> oppList = Database.query(query);
            
            // Query active users if onlyActiveUsers is true
            Set<Id> activeUserIds = new Set<Id>();
            if (onlyActiveUsers) {
                activeUserIds = new Map<Id, User>([
                    SELECT Id 
                    FROM User 
                    WHERE IsActive = true
                ]).keySet();
            }
            // Query all territory assignments
            List<Territory_Assignment__c> lstTA = [SELECT Id, State_Province__c, Zip_Code_Split__c,AE__c, AE__r.Name, SA__c, SA__r.Name, CAM__c, CAM__r.Name,Country__c FROM Territory_Assignment__c];
            
            // Create mapping of state to territory assignment
            Map<String, Territory_Assignment__c> mapStateWithTA = new Map<String, Territory_Assignment__c>();
            Map<String, Territory_Assignment__c> mapCountryWithTA = new Map<String, Territory_Assignment__c>();
            Map<String, Territory_Assignment__c> mapNj = new Map<String, Territory_Assignment__c>();
            Map<String, Territory_Assignment__c> mapCa = new Map<String, Territory_Assignment__c>();
            
            // Create a map of country to territory assignment
            for(Territory_Assignment__c ta: lstTA) {
                if(String.isNotBlank(ta.Country__c)) {
                    mapStateWithTA.put(ta.Country__c, ta);
                }
                
                // Create state-level map for US territories
                if(String.isNotBlank(ta.State_Province__c)) {
                    List<String> states = ta.State_Province__c.split(';');
                    for(String state : states) {
                        mapStateWithTA.put(state.trim(), ta);
                    }
                }
                
                if(String.isNotBlank(ta.State_Province__c) && ta.Zip_Code_Split__c != null) {
                    if(ta.State_Province__c.contains('NJ') && ta.Zip_Code_Split__c != null) {
                        mapNj.put(ta.Zip_Code_Split__c, ta);
                    }
                }
                
                if(String.isNotBlank(ta.State_Province__c) && ta.Zip_Code_Split__c != null) {
                    if(ta.State_Province__c.contains('CA') && ta.Zip_Code_Split__c != null) {
                        mapCa.put(ta.Zip_Code_Split__c, ta);
                    }
                }
            }
            
            // Add this to your result map in the searchMismatchedOpportunities method before returning
            Map<String, Map<String, String>> territoryAssignments = new Map<String, Map<String, String>>();
            
            // For each state in mapStateWithTA
            for(String state : mapStateWithTA.keySet()) {
                Territory_Assignment__c ta = mapStateWithTA.get(state);
                Map<String, String> stateMapping = new Map<String, String>();
                
                if(ta.AE__c != null) stateMapping.put('AEName', ta.AE__r.Name);
                if(ta.SA__c != null) stateMapping.put('SAName', ta.SA__r.Name);
                if(ta.CAM__c != null) stateMapping.put('CAMName', ta.CAM__r.Name);
                
                territoryAssignments.put(state, stateMapping);
            }
            
            // Add NJ zip code split territory mappings 
            for(String zipSplit : mapNj.keySet()) {
                Territory_Assignment__c ta = mapNj.get(zipSplit);
                Map<String, String> njMapping = new Map<String, String>();
                
                if(ta.AE__c != null) njMapping.put('AEName', ta.AE__r.Name);
                if(ta.SA__c != null) njMapping.put('SAName', ta.SA__r.Name);
                if(ta.CAM__c != null) njMapping.put('CAMName', ta.CAM__r.Name);
                
                // The key format should be "NJ_" plus the zip split code
                territoryAssignments.put('NJ_' + zipSplit, njMapping);
                
            }
            
            // Add NJ zip code split territory mappings 
            for(String zipSplit : mapCa.keySet()) {
                Territory_Assignment__c ta = mapCa.get(zipSplit);
                Map<String, String> caMapping = new Map<String, String>();
                
                if(ta.AE__c != null) caMapping.put('AEName', ta.AE__r.Name);
                if(ta.SA__c != null) caMapping.put('SAName', ta.SA__r.Name);
                if(ta.CAM__c != null) caMapping.put('CAMName', ta.CAM__r.Name);
                
                // The key format should be "NJ_" plus the zip split code
                territoryAssignments.put('CA_' + zipSplit, caMapping);
                
            }
            
            
            // Get User Ids for special cases (MSP, Saudi Arabia)
            Map<String, Id> userNameToIdMap = new Map<String, Id>();
            for(User u : [SELECT Id, Name FROM User WHERE IsActive = true]) {
                userNameToIdMap.put(u.Name, u.Id);
            }
            
            // Find mismatched opportunities
            List<Opportunity> mismatchedOpportunities = new List<Opportunity>();
            Set<Id> mismatchedIds = new Set<Id>();
            
            // Create a map to track state-wise mismatch counts
            Map<String, Map<String, Object>> stateMismatchCounts = new Map<String, Map<String, Object>>();
            
            // Create a map to track state-wise mismatch IDs
            Map<String, Set<Id>> stateMismatchIds = new Map<String, Set<Id>>();
            Map<String, Map<String, String>> territoryMappings = new Map<String, Map<String, String>>();
            
            // Add territory mappings for special countries
            for(Territory_Assignment__c ta : lstTA) {
                if(ta.Country__c == 'Japan') {
                    Map<String, String> japanMapping = new Map<String, String>();
                    if(ta.AE__c != null) japanMapping.put('AE', ta.AE__r.Name);
                    if(ta.SA__c != null) japanMapping.put('SA', ta.SA__r.Name);
                    territoryMappings.put('Japan', japanMapping);
                }
                if(ta.Country__c == 'Saudi Arabia') {
                    Map<String, String> saudiMapping = new Map<String, String>();
                    if(ta.AE__c != null) saudiMapping.put('AE', ta.AE__r.Name);
                    territoryMappings.put('Saudi Arabia', saudiMapping);
                }
            }
            
            
            // Hardcoded values for special cases (MSP, Saudi)
            Id expectedMSPOwnerId = userNameToIdMap.get('Zoe Gum');
            Id expectedSaudiOwnerId = userNameToIdMap.get('Vivek Khemani');
            
            // Add all users to name-to-id map for frontend use
            for(Territory_Assignment__c ta : lstTA) {
                if(ta.AE__c != null) userNameToIdMap.put(ta.AE__r.Name, ta.AE__c);
                if(ta.SA__c != null) userNameToIdMap.put(ta.SA__r.Name, ta.SA__c);
                if(ta.CAM__c != null) userNameToIdMap.put(ta.CAM__r.Name, ta.CAM__c);
            }
            List<Opportunity> filteredOppList = new List<Opportunity>();
            for(Opportunity opp: oppList) {
                if (!onlyActiveUsers || 
                    (activeUserIds.contains(opp.OwnerId) && 
                     (opp.SA__c == null || activeUserIds.contains(opp.SA__c)) && 
                     (opp.CAM__c == null || activeUserIds.contains(opp.CAM__c)))) {
                         Boolean isMismatch = false;
                         Boolean aeMismatch = false;
                         Boolean saMismatch = false;
                         Boolean adrMismatch = false;
                         
                         // Special handling for Saudi Arabia and Japan, dynamically get Territory_Assignment based on Country__c
                         if(billingCountryCode == 'SA' || billingCountryCode == 'JP') {
                             String billingCountry = '';
                             if(billingCountryCode != null){
                                 if(billingCountryCode == 'SA'){
                                     billingCountry = 'Saudi Arabia';
                                 }else{
                                     billingCountry = 'Japan';
                                 }
                                 
                             }
                             
                             Territory_Assignment__c ta = mapStateWithTA.get(billingCountry);
                             // Check if territory assignment exists for the given country
                             if (ta.Country__c == 'Saudi Arabia') {
                                 aeMismatch = (ta.AE__c != null && opp.OwnerId != ta.AE__c);
                                 isMismatch = aeMismatch;
                             }else if(ta.Country__c == 'Japan'){
                                 aeMismatch = (ta.AE__c != null && opp.OwnerId != ta.AE__c);
                                 saMismatch = (ta.SA__c != null && opp.SA__c != ta.SA__c);
                                 isMismatch = (aeMismatch || saMismatch);
                             }
                         }
                         // For MSP accounts, only check owner against expectedMSPOwnerId
                         else if(opp.Account.Type == 'MSP Account') {
                             Map<String, String> usMapping = new Map<String, String>();
                             aeMismatch = (opp.OwnerId != expectedMSPOwnerId);
                             isMismatch = aeMismatch;
                             territoryMappings.put('United States', usMapping);
                         } 
                         // For non-MSP accounts in US, check against territory mapping
                         else if(opp.Billing_Address__StateCode__s != null) {
                             Map<String, String> usMapping = new Map<String, String>();
                             Territory_Assignment__c ta = null;
                             
                             // Special handling for New Jersey zip code split
                             if(opp.Billing_Address__StateCode__s == 'NJ') {
                                 String postalCode = opp.Billing_Address__PostalCode__s;
                                 
                                 // Check if postalCode is not null before proceeding
                                 if(postalCode != null) {
                                     if(postalCode.startsWith('070') || postalCode.startsWith('071') || postalCode.startsWith('072')) {
                                         ta = mapNj.get('NJ 1');
                                     } else {
                                         ta = mapNj.get('NJ 2');
                                     }
                                 } else {
                                     // Default to NJ 2 if postal code is null
                                     ta = mapNj.get('NJ 2');
                                 }
                             }else if(opp.Billing_Address__StateCode__s == 'CA'){
                                 String zipCodeSplit = opp.Zip_Code_Split__c;
                                 
                                 // Check if zipCodeSplit is not null before proceeding
                                 if(zipCodeSplit != null) {
                                     if(zipCodeSplit == 'Northern California') {
                                         ta = mapCa.get('Northern California');  // FIXED: Use mapCa instead of mapNj
                                     } else {
                                         ta = mapCa.get('Southern California');  // FIXED: Use mapCa instead of mapNj
                                     }
                                 }
                             } else {
                                 // For non-NJ states
                                 ta = mapStateWithTA.get(opp.Billing_Address__StateCode__s);
                             }
                             
                             if(ta != null) {
                                 // Check AE, SA, and CAM assignments
                                 aeMismatch = (ta.AE__c != null && opp.OwnerId != ta.AE__c);
                                 saMismatch = (ta.SA__c != null && opp.SA__c != ta.SA__c);
                                 adrMismatch = (ta.CAM__c != null && opp.CAM__c != ta.CAM__c);
                                 
                                 isMismatch = (aeMismatch || saMismatch || adrMismatch);
                                 
                                 // Add US territory mapping to the result
                                 if(ta.AE__c != null) usMapping.put('AE', ta.AE__r.Name);
                                 if(ta.SA__c != null) usMapping.put('SA', ta.SA__r.Name);
                                 if(ta.CAM__c != null) usMapping.put('CAM', ta.CAM__r.Name);
                                 
                                 territoryMappings.put('United States', usMapping);
                             }
                         }
                         
                         // Only add to mismatched list if there's an actual mismatch
                         if(isMismatch) {
                             mismatchedOpportunities.add(opp);
                             mismatchedIds.add(opp.Id);
                             filteredOppList.add(opp);
                             // Update state summary counts
                             String stateKey = opp.Billing_Address__StateCode__s + '_' + opp.Billing_Address__CountryCode__s;
                             if(!stateMismatchCounts.containsKey(stateKey)) {
                                 stateMismatchCounts.put(stateKey, new Map<String, Object>{
                                     'BillingState' => opp.Billing_Address__StateCode__s,
                                         'BillingCountry' => opp.Billing_Address__CountryCode__s,
                                         'AEMismatchCount' => 0,
                                         'SAMismatchCount' => 0,
                                         'ADRMismatchCount' => 0,
                                         'TotalAccounts' => 0
                                         });
                             }
                             
                             // Track IDs per state
                             if(!stateMismatchIds.containsKey(stateKey)) {
                                 stateMismatchIds.put(stateKey, new Set<Id>());
                             }
                             stateMismatchIds.get(stateKey).add(opp.Id);
                             
                             Map<String, Object> stateCounts = stateMismatchCounts.get(stateKey);
                             if(aeMismatch) stateCounts.put('AEMismatchCount', (Integer)stateCounts.get('AEMismatchCount') + 1);
                             if(saMismatch) stateCounts.put('SAMismatchCount', (Integer)stateCounts.get('SAMismatchCount') + 1);
                             if(adrMismatch) stateCounts.put('ADRMismatchCount', (Integer)stateCounts.get('ADRMismatchCount') + 1);
                             stateCounts.put('TotalAccounts', (Integer)stateCounts.get('TotalAccounts') + 1);
                         }
                     }
            }
            
            oppList = filteredOppList;
            
            // Convert state summary map to list for datatable
            List<Map<String, Object>> stateSummaryList = new List<Map<String, Object>>();
            for(String stateKey : stateMismatchCounts.keySet()) {
                Map<String, Object> summaryItem = stateMismatchCounts.get(stateKey);
                // Convert Set<Id> to comma-separated string
                if(stateMismatchIds.containsKey(stateKey)) {
                    String idList = String.join(new List<Id>(stateMismatchIds.get(stateKey)), ',');
                    summaryItem.put('MismatchedIds', idList);
                } else {
                    summaryItem.put('MismatchedIds', '');
                }
                stateSummaryList.add(summaryItem);
            }
            
            // Return results
            Map<String, Object> result = new Map<String, Object>();
            result.put('mismatchedAccounts', mismatchedOpportunities);
            result.put('mismatchCount', mismatchedOpportunities.size());
            result.put('mismatchedIds', mismatchedIds);
            result.put('stateSummary', stateSummaryList);
            result.put('userIdMap', userNameToIdMap);
            result.put('territoryMappings', territoryMappings);
            result.put('territoryAssignments', territoryAssignments);
            
            return result;
        }catch(Exception ex){
            NileException.logException(ex);
            return null;
        } //End of catch
    }
    
    /**@@
#Method Name   : searchMismatchedLeads
#DESCRIPTION   : This method is used to get Mismatched Leads
#Paramaters    : billingCountry (String), startDate (String), endDate (String)
#Return Type   : Map<String, Object> 
@@**/
    @AuraEnabled
    public static Map<String, Object> searchMismatchedLeads(String billingCountry, String startDate, String endDate, Boolean onlyActiveUsers, String leadSource, String selectedAE, String selectedSA, String selectedISR, String selectedOwner) {
        try {
            system.debug(selectedAE+'selectedAE');
            system.debug(selectedSA+'selectedSA');
            system.debug(selectedISR+'selectedISR');
            system.debug(selectedOwner+'selectedOwner');
            // Existing query base remains the same
            String baseQuery = 'SELECT Id, CreatedDate, IsConverted, Name, AE__c, AE_Name__c, SA__c, Zip_Code_Split__c, PostalCode, SA_Name__c, ADR__c, ADR_Name__c, OwnerId, Owner.Name, State, Country, LeadSource FROM Lead WHERE Status != \'Disqualified\'AND Status != \'Qualified\' AND Bypass_Territory_assignment__c = false AND IsConverted = false';
            
            // List to store conditions
            List<String> conditions = new List<String>();
            
            // Add country filter
            if (String.isNotBlank(billingCountry)) {
                conditions.add('Country = :billingCountry');
            }
            
            // If start date is provided
            if (String.isNotBlank(startDate)) {
                Date startDateValue = Date.valueOf(startDate);
                conditions.add('CreatedDate >= :startDateValue');
            }
            
            // If end date is provided
            if (String.isNotBlank(endDate)) {
                Date endDateValue = Date.valueOf(endDate);
                // Add one day to include records created on the end date
                endDateValue = endDateValue.addDays(1);
                conditions.add('CreatedDate < :endDateValue');
            }
            
            // If lead source is provided
            if (String.isNotBlank(leadSource)) {
                if (leadSource == 'Non-Partner Registered') {
                    // For Non-Partner Registered, include all leads except Partner Registered
                    conditions.add('LeadSource != \'Partner Registered\'');
                } else {
                    // For specific lead sources like Partner Registered
                    conditions.add('LeadSource = :leadSource');
                }
            }
            
            if (String.isNotBlank(selectedAE)) {
                conditions.add('AE__c = :selectedAE');
            }
            
            if (String.isNotBlank(selectedSA)) {
                conditions.add('SA__c = :selectedSA');
            }
            
            if (String.isNotBlank(selectedISR)) {
                conditions.add('ADR__c = :selectedISR');
            }
            
            if (String.isNotBlank(selectedOwner)) {
                conditions.add('OwnerId = :selectedOwner');
            }
            
            // Append conditions to the query
            if (!conditions.isEmpty()) {
                baseQuery += ' AND ' + String.join(conditions, ' AND ');
            }
            
            // Add ORDER BY clause
            baseQuery += ' ORDER BY CreatedDate DESC';
            
            // Execute the query
            List<Lead> ldList = Database.query(baseQuery);
            
            // Get User Ids for all the territory representatives with their active status
            Map<String, User> userNameToIdMap = new Map<String, User>();
            for(User u : [SELECT Id, Name, IsActive FROM User WHERE IsActive = true OR IsActive = false]) {
                userNameToIdMap.put(u.Name, u);
            }
            
            // Get Territory Assignment records
            List<Territory_Assignment__c> lstTA = [SELECT Id, State_Province__c, Zip_Code_Split__c,AE__c, AE__r.Name, SA__c, SA__r.Name, ADR__c, ADR__r.Name, Country__c FROM Territory_Assignment__c];
            
            // Create a unified map for both state and country-based assignments
            Map<String, Territory_Assignment__c> mapAssignments = new Map<String, Territory_Assignment__c>();
            
            Map<String, Territory_Assignment__c> mapNj = new Map<String, Territory_Assignment__c>();
            Map<String, Territory_Assignment__c> mapCa = new Map<String, Territory_Assignment__c>();
            // Create mappings for JavaScript component
            Map<String, Map<String, String>> territoryMappingsForJS = new Map<String, Map<String, String>>();
            
            // Process country-based assignments first (Japan, Saudi Arabia, etc.)
            for(Territory_Assignment__c ta: lstTA) {
                if(String.isNotBlank(ta.State_Province__c) && ta.Zip_Code_Split__c != null) {
                    if(ta.State_Province__c.contains('NJ') && ta.Zip_Code_Split__c != null) {
                        mapNj.put(ta.Zip_Code_Split__c, ta);
                        
                        // Create mapping for JS component for NJ zip code splits
                        territoryMappingsForJS.put(ta.Zip_Code_Split__c, new Map<String, String>{
                            'AE' => ta.AE__r.Name,
                                'SA' => ta.SA__r.Name,
                                'ADR' => ta.ADR__r.Name
                                });
                    }
                }
                
                if(String.isNotBlank(ta.State_Province__c) && ta.Zip_Code_Split__c != null) {
                    if(ta.State_Province__c.contains('CA') && ta.Zip_Code_Split__c != null) {
                        mapCa.put(ta.Zip_Code_Split__c, ta);
                        
                        // Create mapping for JS component for NJ zip code splits
                        territoryMappingsForJS.put(ta.Zip_Code_Split__c, new Map<String, String>{
                            'AE' => ta.AE__r.Name,
                                'SA' => ta.SA__r.Name,
                                'ADR' => ta.ADR__r.Name
                                });
                    }
                }
                
                if(String.isNotBlank(ta.Country__c)) {
                    mapAssignments.put(ta.Country__c, ta);
                    
                    // Create mapping for JS component for country
                    territoryMappingsForJS.put(ta.Country__c, new Map<String, String>{
                        'AE' => ta.AE__r.Name,
                            'SA' => ta.SA__r.Name,
                            'ADR' => ta.ADR__r.Name
                            });
                }
            }
            
            // Now process state-based assignments
            for(Territory_Assignment__c ta: lstTA) {
                if(String.isNotBlank(ta.State_Province__c)) {
                    String[] arrayState = ta.State_Province__c.split(';');
                    for(String strState: arrayState) {
                        String state = strState.trim();
                        mapAssignments.put(state, ta);
                        
                        // Create mapping for JS component for state
                        territoryMappingsForJS.put(state, new Map<String, String>{
                            'AE' => ta.AE__r.Name,
                                'SA' => ta.SA__r.Name,
                                'ADR' => ta.ADR__r.Name
                                });
                    }
                }
            }
            
            // Find mismatched leads
            List<Lead> mismatchedLeads = new List<Lead>();
            Set<Id> mismatchedIds = new Set<Id>();
            
            // Create a map to track state-wise mismatch counts
            Map<String, Map<String, Object>> stateMismatchCounts = new Map<String, Map<String, Object>>();
            
            // Create a map to track state-wise mismatch IDs
            Map<String, Set<Id>> stateMismatchIds = new Map<String, Set<Id>>();
            
            for(Lead ld: ldList) {
                Boolean isMismatch = false;
                Boolean aeMismatch = false;
                Boolean saMismatch = false;
                Boolean adrMismatch = false;
                
                Territory_Assignment__c ta = null;
                
                if(onlyActiveUsers) {
                    Boolean isAllAssignedUsersActive = true;
                    
                    // Comprehensive check for all assigned users being active
                    // Check AE
                    if(ld.AE__c != null) {
                        User aeUser = userNameToIdMap.get(ld.AE_Name__c);
                        if(aeUser == null || !aeUser.IsActive) {
                            isAllAssignedUsersActive = false;
                        }
                    }
                    
                    // Check SA (for Partner Registered or specific countries like Japan)
                    if(ld.SA__c != null) {
                        User saUser = userNameToIdMap.get(ld.SA_Name__c);
                        if(saUser == null || !saUser.IsActive) {
                            isAllAssignedUsersActive = false;
                        }
                    }
                    
                    // Check ADR/ISR (for non-partner leads)
                    if(ld.ADR__c != null) {
                        User adrUser = userNameToIdMap.get(ld.ADR_Name__c);
                        if(adrUser == null || !adrUser.IsActive) {
                            isAllAssignedUsersActive = false;
                        }
                    }
                    
                    // If not all assigned users are active, skip this lead
                    if(!isAllAssignedUsersActive) {
                        continue;
                    }
                }
                
                // Special handling for specific countries
                if(billingCountry == 'Saudi Arabia' || billingCountry == 'Japan') {
                    ta = mapAssignments.get(billingCountry);
                    
                    if(ta != null) {
                        if(billingCountry == 'Saudi Arabia') {
                            aeMismatch = (ta.AE__c != null && ld.OwnerId != ta.AE__c);
                            isMismatch = aeMismatch;
                        } else if(billingCountry == 'Japan') {
                            aeMismatch = (ta.AE__c != null && ld.OwnerId != ta.AE__c);
                            saMismatch = (ta.SA__c != null && ld.SA__c != ta.SA__c);
                            isMismatch = (aeMismatch || saMismatch);
                        }
                    }
                }
                // Special handling for NJ based on zip code
                else if(ld.State == 'NJ') {
                    // Check zip code to determine which NJ territory to use
                    if(ld.PostalCode != null && (ld.PostalCode.startsWith('070') || ld.PostalCode.startsWith('071') || ld.PostalCode.startsWith('072'))) {
                        ta = mapNj.get('NJ 1');
                    } else if(ld.PostalCode != null){
                        ta = mapNj.get('NJ 2');
                    }
                    system.debug(ld.State+'=====state===');
                    system.debug(ld+'=====ld===');
                    if(ta != null) {
                        // Different logic for Partner Registered and Non-Partner Leads
                        if(ld.LeadSource == 'Partner Registered') {
                            aeMismatch = (ta.AE__c != null && ld.OwnerId != ta.AE__c);
                            saMismatch = (ta.SA__c != null && ld.SA__c != ta.SA__c);
                            adrMismatch = (ta.ADR__c != null && ld.ADR__c != ta.ADR__c);
                        } else {
                            // For non-partner leads, check differently
                            aeMismatch = (ta.AE__c != null && ld.AE_Name__c != ta.AE__r.Name);
                            saMismatch = (ta.SA__c != null && ld.SA_Name__c != ta.SA__r.Name);
                            adrMismatch = (ta.ADR__c != null && ld.Owner.Name != ta.ADR__r.Name);
                        }
                        isMismatch = (aeMismatch || saMismatch || adrMismatch);
                    }
                }
                // Special handling for CA based on zip code split
                else if(ld.State == 'CA') {
                    // Check zip code split to determine which CA territory to use
                    if(ld.Zip_Code_Split__c != null && ld.Zip_Code_Split__c == 'Northern California') {
                        ta = mapCa.get('Northern California');
                    } else {
                        ta = mapCa.get('Southern California');
                    }
                    
                    if(ta != null) {
                        // Different logic for Partner Registered and Non-Partner Leads
                        if(ld.LeadSource == 'Partner Registered') {
                            aeMismatch = (ta.AE__c != null && ld.OwnerId != ta.AE__c);
                            saMismatch = (ta.SA__c != null && ld.SA__c != ta.SA__c);
                            adrMismatch = (ta.ADR__c != null && ld.ADR__c != ta.ADR__c);
                        } else {
                            // For non-partner leads, check differently
                            aeMismatch = (ta.AE__c != null && ld.AE_Name__c != ta.AE__r.Name);
                            saMismatch = (ta.SA__c != null && ld.SA_Name__c != ta.SA__r.Name);
                            adrMismatch = (ta.ADR__c != null && ld.Owner.Name != ta.ADR__r.Name);
                        }
                        isMismatch = (aeMismatch || saMismatch || adrMismatch);
                    }
                }
                // For other state-based leads
                else {
                    // Match by state
                    if(String.isNotBlank(ld.State) && mapAssignments.containsKey(ld.State)) {
                        ta = mapAssignments.get(ld.State);
                        system.debug(ld+'@@@@ld====');
                        // Different logic for Partner Registered and Non-Partner Leads
                        if(ld.LeadSource == 'Partner Registered') {
                            aeMismatch = (ta.AE__c != null && ld.OwnerId != ta.AE__c);
                            saMismatch = (ta.SA__c != null && ld.SA__c != ta.SA__c);
                            adrMismatch = (ta.ADR__c != null && ld.ADR__c != ta.ADR__c);
                        } else {
                            // For non-partner leads, check differently
                            aeMismatch = (ta.AE__c != null && ld.AE_Name__c != ta.AE__r.Name);
                            saMismatch = (ta.SA__c != null && ld.SA_Name__c != ta.SA__r.Name);
                            adrMismatch = (ta.ADR__c != null && ld.Owner.Name != ta.ADR__r.Name);
                        }
                        isMismatch = (aeMismatch || saMismatch || adrMismatch);
                    }
                }
                
                // Only add to mismatched list if applicable criteria don't match
                if(isMismatch && ta != null) {
                    mismatchedLeads.add(ld);
                    mismatchedIds.add(ld.Id);
                    
                    // Update state summary counts - use country for country-specific entries
                    String stateKey = String.isBlank(ld.State) ? ld.Country : ld.State + '_' + ld.Country;
                    
                    // Special handling for NJ and CA
                    if(ld.State == 'NJ' && ld.PostalCode != null) {
                        if(ld.PostalCode.startsWith('070') || 
                           ld.PostalCode.startsWith('071') || 
                           ld.PostalCode.startsWith('072')) {
                               stateKey = 'NJ 1_' + ld.Country;
                           } else {
                               stateKey = 'NJ 2_' + ld.Country;
                           }
                    }
                    
                    if(ld.State == 'CA' && ld.Zip_Code_Split__c != null) {
                        if(ld.Zip_Code_Split__c == 'Northern California') {
                            stateKey = 'Northern California_' + ld.Country;
                        } else {
                            stateKey = 'Southern California_' + ld.Country;
                        }
                    }
                    
                    if(!stateMismatchCounts.containsKey(stateKey)) {
                        stateMismatchCounts.put(stateKey, new Map<String, Object>{
                            'BillingState' => ld.State == 'NJ' ? (stateKey.startsWith('NJ 1') ? 'NJ 1' : 'NJ 2') : 
                            ld.State == 'CA' ? (stateKey.contains('Northern') ? 'Northern California' : 'Southern California') : ld.State,
                                'BillingCountry' => ld.Country,
                                'AEMismatchCount' => 0,
                                'SAMismatchCount' => 0,
                                'ADRMismatchCount' => 0,
                                'TotalAccounts' => 0
                                });
                    }
                    
                    // Track IDs per state
                    if(!stateMismatchIds.containsKey(stateKey)) {
                        stateMismatchIds.put(stateKey, new Set<Id>());
                    }
                    stateMismatchIds.get(stateKey).add(ld.Id);
                    
                    Map<String, Object> stateCounts = stateMismatchCounts.get(stateKey);
                    if(aeMismatch) stateCounts.put('AEMismatchCount', (Integer)stateCounts.get('AEMismatchCount') + 1);
                    if(saMismatch) stateCounts.put('SAMismatchCount', (Integer)stateCounts.get('SAMismatchCount') + 1);
                    if(adrMismatch) stateCounts.put('ADRMismatchCount', (Integer)stateCounts.get('ADRMismatchCount') + 1);
                    stateCounts.put('TotalAccounts', (Integer)stateCounts.get('TotalAccounts') + 1);
                }
            }
            
            // Convert state summary map to list for datatable
            List<Map<String, Object>> stateSummaryList = new List<Map<String, Object>>();
            for(String stateKey : stateMismatchCounts.keySet()) {
                Map<String, Object> summaryItem = stateMismatchCounts.get(stateKey);
                // Convert Set<Id> to comma-separated string
                if(stateMismatchIds.containsKey(stateKey)) {
                    String idList = String.join(new List<Id>(stateMismatchIds.get(stateKey)), ',');
                    summaryItem.put('MismatchedIds', idList);
                } else {
                    summaryItem.put('MismatchedIds', '');
                }
                stateSummaryList.add(summaryItem);
            }
            
            // Return results
            Map<String, Object> result = new Map<String, Object>();
            result.put('mismatchedAccounts', mismatchedLeads);
            result.put('mismatchCount', mismatchedLeads.size());
            result.put('mismatchedIds', mismatchedIds);
            result.put('stateSummary', stateSummaryList);
            result.put('userIdMap', userNameToIdMap);
            result.put('territoryMappings', territoryMappingsForJS);
            
            return result;
        }catch(Exception ex){
            NileException.logException(ex);
            return null;
        } //End of catch
    }
    
    /**@@
#Method Name   : updateLeadOwners
#DESCRIPTION   : This method is used to update Mismatched Leads Owner
#Paramaters    : updateDataJson (String)
#Return Type   : String 
@@**/
    @AuraEnabled
    public static String updateLeadOwners(String updateDataJson) {
        try {
            List<UpdateDataWrapper> updateDataList = 
                (List<UpdateDataWrapper>) JSON.deserialize(updateDataJson, List<UpdateDataWrapper>.class);
            
            if (updateDataList.isEmpty()) return 'No Leads to update';
            
            Id jobId = System.enqueueJob(new LeadAsyncUpdater(updateDataList, 'OwnerId'));
            return String.valueOf(jobId);
        } catch (Exception e) {
            NileException.logException(e);
            return 'Error: ' + e.getMessage();
        }
    }
    
    
    /**@@
#Method Name   : updateLeadSA
#DESCRIPTION   : This method is used to update Mismatched Leads SA
#Paramaters    : updateDataJson (String)
#Return Type   : String 
@@**/
    @AuraEnabled
    public static String updateLeadSA(String updateDataJson) {
        try {
            List<UpdateDataWrapper> updateDataList = 
                (List<UpdateDataWrapper>) JSON.deserialize(updateDataJson, List<UpdateDataWrapper>.class);
            
            if (updateDataList.isEmpty()) return 'No Leads to update';
            
            Id jobId = System.enqueueJob(new LeadAsyncUpdater(updateDataList, 'SA__c'));
            return String.valueOf(jobId);
        } catch (Exception e) {
            NileException.logException(e);
            return 'Error: ' + e.getMessage();
        }
    }
    
    /**@@
#Method Name   : updateLeadADR
#DESCRIPTION   : This method is used to update Mismatched Leads ADR
#Paramaters    : updateDataJson (String)
#Return Type   : String 
@@**/
    @AuraEnabled
    public static String updateLeadADR(String updateDataJson) {
        try {
            List<UpdateDataWrapper> updateDataList = 
                (List<UpdateDataWrapper>) JSON.deserialize(updateDataJson, List<UpdateDataWrapper>.class);
            
            if (updateDataList.isEmpty()) return 'No Leads to update';
            
            Id jobId = System.enqueueJob(new LeadAsyncUpdater(updateDataList, 'ADR__c'));
            return String.valueOf(jobId);
        } catch (Exception e) {
            NileException.logException(e);
            return 'Error: ' + e.getMessage();
        }
    }
    
    /**@@
#Method Name   : updateLeadAE
#DESCRIPTION   : This method is used to update Mismatched Leads AE
#Paramaters    : updateDataJson (String)
#Return Type   : String 
@@**/
    @AuraEnabled
    public static String updateLeadAE(String updateDataJson) {
        try {
            List<UpdateDataWrapper> updateDataList = 
                (List<UpdateDataWrapper>) JSON.deserialize(updateDataJson, List<UpdateDataWrapper>.class);
            
            if (updateDataList.isEmpty()) return 'No Leads to update';
            
            Id jobId = System.enqueueJob(new LeadAsyncUpdater(updateDataList, 'AE__c'));
            return String.valueOf(jobId);
        } catch (Exception e) {
            NileException.logException(e);
            return 'Error: ' + e.getMessage();
        }
    }
    
    /**@@
#Method Name   : updateAccountOwners
#DESCRIPTION   : This method is used to update Mismatched Leads Owner
#Paramaters    : updateDataJson (String)
#Return Type   : String 
@@**/
    @AuraEnabled
    public static String updateAccountOwners(String updateDataJson) {
        try {
            List<UpdateDataWrapper> updateDataList = 
                (List<UpdateDataWrapper>) JSON.deserialize(updateDataJson, List<UpdateDataWrapper>.class);
            
            if (updateDataList.isEmpty()) {
                return 'No Accounts to update';
            }
            
            Id jobId = System.enqueueJob(new AccountAsyncUpdater(updateDataList, 'OwnerId'));
            return String.valueOf(jobId);
            
        } catch (Exception e) {
            NileException.logException(e);
            return 'Error: ' + e.getMessage();
        }
    }
    
    @AuraEnabled
    public static String updateAccountSA(String updateDataJson) {
        try {
            List<UpdateDataWrapper> updateDataList = 
                (List<UpdateDataWrapper>) JSON.deserialize(updateDataJson, List<UpdateDataWrapper>.class);
            
            if (updateDataList.isEmpty()) {
                return 'No Accounts to update';
            }
            
            Id jobId = System.enqueueJob(new AccountAsyncUpdater(updateDataList, 'SA__c'));
            return String.valueOf(jobId);
            
        } catch (Exception e) {
            NileException.logException(e);
            return 'Error: ' + e.getMessage();
        }
    }
    
    @AuraEnabled
    public static String updateAccountADR(String updateDataJson) {
        try {
            List<UpdateDataWrapper> updateDataList = 
                (List<UpdateDataWrapper>) JSON.deserialize(updateDataJson, List<UpdateDataWrapper>.class);
            
            if (updateDataList.isEmpty()) {
                return 'No Accounts to update';
            }
            
            Id jobId = System.enqueueJob(new AccountAsyncUpdater(updateDataList, 'ADR__c'));
            return String.valueOf(jobId);
            
        } catch (Exception e) {
            NileException.logException(e);
            return 'Error: ' + e.getMessage();
        }
    }
    
    @AuraEnabled
    public static String updateAccountAE(String updateDataJson) {
        try {
            List<UpdateDataWrapper> updateDataList = 
                (List<UpdateDataWrapper>) JSON.deserialize(updateDataJson, List<UpdateDataWrapper>.class);
            
            if (updateDataList.isEmpty()) {
                return 'No Accounts to update';
            }
            
            Id jobId = System.enqueueJob(new AccountAsyncUpdater(updateDataList, 'AE_2__c'));
            return String.valueOf(jobId);
            
        } catch (Exception e) {
            NileException.logException(e);
            return 'Error: ' + e.getMessage();
        }
    }
    
    /**@@
#Method Name   : updateOpportunityOwners
#DESCRIPTION   : This method is used to update Mismatched Opportunities Owner
#Paramaters    : updateDataJson (String)
#Return Type   : String 
@@**/
    @AuraEnabled
    public static String updateOpportunityOwners(String updateDataJson) {
        try {
            List<UpdateDataWrapper> updateDataList = 
                (List<UpdateDataWrapper>) JSON.deserialize(updateDataJson, List<UpdateDataWrapper>.class);
            
            if (updateDataList.isEmpty()) return 'No Opportunities to update';
            
            Id jobId = System.enqueueJob(new OpportunityAsyncUpdater(updateDataList, 'OwnerId'));
            return String.valueOf(jobId);
        } catch (Exception e) {
            NileException.logException(e);
            return 'Error: ' + e.getMessage();
        }
    }
    
    
    /**@@
#Method Name   : updateOpportunitySA
#DESCRIPTION   : This method is used to update Mismatched Opportunities SA
#Paramaters    : updateDataJson (String)
#Return Type   : String 
@@**/
    @AuraEnabled
    public static String updateOpportunitySA(String updateDataJson) {
        try {
            List<UpdateDataWrapper> updateDataList = 
                (List<UpdateDataWrapper>) JSON.deserialize(updateDataJson, List<UpdateDataWrapper>.class);
            
            if (updateDataList.isEmpty()) return 'No Opportunities to update';
            
            Id jobId = System.enqueueJob(new OpportunityAsyncUpdater(updateDataList, 'SA__c'));
            return String.valueOf(jobId);
        } catch (Exception e) {
            NileException.logException(e);
            return 'Error: ' + e.getMessage();
        }
    }
    
    /**@@
#Method Name   : updateOpportunityADR
#DESCRIPTION   : This method is used to update Mismatched Opportunities ADR
#Paramaters    : updateDataJson (String)
#Return Type   : String 
@@**/
    @AuraEnabled
    public static String updateOpportunityADR(String updateDataJson) {
        try {
            List<UpdateDataWrapper> updateDataList = 
                (List<UpdateDataWrapper>) JSON.deserialize(updateDataJson, List<UpdateDataWrapper>.class);
            
            if (updateDataList.isEmpty()) return 'No Opportunities to update';
            
            Id jobId = System.enqueueJob(new OpportunityAsyncUpdater(updateDataList, 'CAM__c'));
            return String.valueOf(jobId);
        } catch (Exception e) {
            NileException.logException(e);
            return 'Error: ' + e.getMessage();
        }
    }
    
    
    /**@@
#Method Name   : updateOpportunityAE
#DESCRIPTION   : This method is used to update Mismatched Opportunities AE
#Paramaters    : updateDataJson (String)
#Return Type   : String 
@@**/
    @AuraEnabled
    public static String updateOpportunityAE(String updateDataJson) {
        try {
            List<UpdateDataWrapper> updateDataList = 
                (List<UpdateDataWrapper>) JSON.deserialize(updateDataJson, List<UpdateDataWrapper>.class);
            
            if (updateDataList.isEmpty()) return 'No Opportunities to update';
            
            Id jobId = System.enqueueJob(new OpportunityAsyncUpdater(updateDataList, 'AE_2__c'));
            return String.valueOf(jobId);
        } catch (Exception e) {
            NileException.logException(e);
            return 'Error: ' + e.getMessage();
        }
    }

    @AuraEnabled(cacheable=false)
    public static Map<String, Object> getJobStatus(String jobId) {
        Map<String, Object> result = new Map<String, Object>();
        try {
            if (String.isBlank(jobId)) {
                result.put('status', 'Invalid');
                result.put('message', 'Missing job Id');
                return result;
            }
            AsyncApexJob job = [
                SELECT Id, Status, NumberOfErrors, JobItemsProcessed, TotalJobItems
                FROM AsyncApexJob WHERE Id = :jobId LIMIT 1
            ];
            result.put('status', job.Status);
            result.put('errors', job.NumberOfErrors);
            result.put('processed', job.JobItemsProcessed);
            result.put('total', job.TotalJobItems);
            return result;
        } catch (Exception e) {
            NileException.logException(e);
            result.put('status', 'Error');
            result.put('message', e.getMessage());
            return result;
        }
    }
    
    
    // Wrapper class for the JSON data (if not already defined)
    public class UpdateDataWrapper {
        public String Id;
        public String newId;
        public String oldId;
    }
    
    /**@@
#Method Name   : getLeadSourcePicklistValues
#DESCRIPTION   : This method is used to get LeadSource picklist values
#Paramaters    : None
#Return Type   : List<Map<String, String>> 
@@**/
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getLeadSourcePicklistValues() {
        try {
            List<Map<String, String>> picklistValues = new List<Map<String, String>>();
            
            // Add "None" option
            picklistValues.add(new Map<String, String>{
                'label' => '--None--',
                    'value' => ''
                    });
            
            // Add "Partner Registered" (actual picklist value)
            picklistValues.add(new Map<String, String>{
                'label' => 'Partner Registered',
                    'value' => 'Partner Registered'
                    });
            
            // Add "Non-Partner Registered" (represents all other values)
            picklistValues.add(new Map<String, String>{
                'label' => 'Non-Partner Registered',
                    'value' => 'Non-Partner Registered'
                    });
            
            return picklistValues;
        } catch(Exception ex) {
            NileException.logException(ex);
            return new List<Map<String, String>>();
        }
    }
}