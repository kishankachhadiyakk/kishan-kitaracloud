public class AccountTriggerHelper {
	// Fields to track for NetSuite sync
    private static Set<String> netSuiteTrackedFields = new Set<String>{
        'Name', 'Industry', 'NumberOfEmployees', 'CustomerSegment__c'
        // Add other fields that should trigger a NetSuite update
    };
 
    public static void handleNetSuiteUpdates(List<Account> newAccounts, Map<Id, Account> oldMap) {
        try{
            List<Account> accountsToUpdate = new List<Account>();
            
            for (Account acc : newAccounts) {
                Account oldAcc = oldMap.get(acc.Id);
                
                // Check if any tracked field has changed
                Boolean hasChanges = false;
                for (String field : netSuiteTrackedFields) {
                    if (acc.get(field) != oldAcc.get(field)) {
                        hasChanges = true;
                        break;
                    }
                }
                
                // Only send updates for accounts that already have a NetSuite ID and have changes
                if (hasChanges && String.isNotBlank(acc.NetSuite_Id__c)) {
                    accountsToUpdate.add(acc);
                }
            }
            
            // If we have accounts to update, call NetSuite
            if (!accountsToUpdate.isEmpty()) {
                for (Account acc : accountsToUpdate) {
                    String requestBody = buildAccountUpdateRequestBody(acc);
                    if (String.isNotBlank(requestBody)) {
                        NetSuiteIntegrationUtil.sendUpdateToNetSuite(requestBody, acc.Id);
                    }
                }
            }
        }catch (Exception e) {
            System.debug('Error in Account JSON creation: ' + e.getMessage());
            NileException.logException(e);
        }
    } 
    
    public static String buildAccountUpdateRequestBody(Account acc) {
        try {
            // Create a map to hold the fields to update
            Map<String, Object> requestMap = new Map<String, Object>();
            
            // Always include the NetSuite ID
            requestMap.put('id', acc.NetSuite_Id__c);
            requestMap.put('companyName', acc.Name);
            
            // Add optional fields if they exist
            if (acc.Industry != null) {
                String industryVertical = OrderTriggerHelper.mapIndustryVerticalValue(acc.Industry);
                requestMap.put('custentity_nile_sf_industryvertical', industryVertical);
            }
            
            if (acc.NumberOfEmployees != null) {
                requestMap.put('custentity_nile_number_of_emp', String.valueOf(acc.NumberOfEmployees));
            }
            
            if (acc.CustomerSegment__c != null) { 
                String customerSize = OrderTriggerHelper.mapCustomerSizeValue(acc.CustomerSegment__c);
                requestMap.put('custentity_nile_cust_size', customerSize);
            }
                        
            // Convert the map to JSON
            return JSON.serialize(requestMap);
        } catch (Exception e) {
            NileException.logException(e);
            System.debug('Error in Account Update JSON creation: ' + e.getMessage());
            return null;
        }
    }
}