/**@@
#APEX CLASS NAME  : OrderTriggerHelper
#DESCRIPTION      : This Apex class is use to send order to netsuit platform.
Created By        : Kishan Kachhadiya.
@@**/
public class OrderTriggerHelper {
    public static void sendAccountInNetSuite(List<Order> newOrder, Map<Id, Order> oldMap) {
        try{
            Set<Id> accountIds = new Set<Id>();
            for (Order ord : newOrder) {
                accountIds.add(ord.AccountId);
            }
            
            Map<Id, Account> accountMap = new Map<Id, Account>(
                [SELECT Id, NetSuite_Id__c FROM Account WHERE Id IN :accountIds]
            );
            
            for (Order ord : newOrder) {
                Order oldOrder = oldMap.get(ord.Id);
                Account acc = accountMap.get(ord.AccountId);
                if (ord.Status == 'Activated' && oldOrder.Status != 'Activated' && acc != null && String.isBlank(acc.NetSuite_Id__c)) {
                    String requestBody = buildAccountRequestBody(ord.AccountId);                
                    NetSuiteIntegrationUtil.sendApiRequest(requestBody, ord.AccountId);
                }
            }
        } catch (Exception e) {
            NileException.logException(e);
            System.debug('Error in Account JSON creation: ' + e.getMessage());
        }   
    }
    
    public static String buildAccountRequestBody(Id accountId) {
        try {
            Account acct = [
                SELECT Id, Name, NumberOfEmployees, Industry, CustomerSegment__c FROM Account WHERE Id = :accountId
            ];
            
            String requestBody = '{ ';
            requestBody += '"externalid":"' + acct.Id + '",';
            requestBody += '"companyName":"' + acct.Name + '",';
            requestBody += '"entityid":"' + acct.Name + '",';
            requestBody += '"subsidiary":"1",';
            requestBody += '"isPerson":"False",';
            
            String industryVertical = mapIndustryVerticalValue(acct.Industry);
            requestBody += '"custentity_nile_sf_industryvertical":"' + industryVertical + '",';
            
            String numEmployees = String.valueOf(acct.NumberOfEmployees != null ? 
                                                 Integer.valueOf(acct.NumberOfEmployees) : 0);
            requestBody += '"custentity_nile_number_of_emp":"' + numEmployees + '",';
            
            String customerSize = mapCustomerSizeValue(acct.CustomerSegment__c);
            requestBody += '"custentity_nile_cust_size":"' + customerSize + '"';
            
            requestBody += '}'; // close main JSON
            
            return requestBody;
        } catch (Exception e) {
            System.debug('Error in Account JSON creation: ' + e.getMessage());
            NileException.logException(e);
            return null;
        }
    }
    
    // Helper method to map Industry Vertical to corresponding values
    public static String mapIndustryVerticalValue(String industryVertical) {
        try{
            List<Netsuite_Field_Mapping__mdt> mappings = [SELECT SFDC_Picklist_Value__c, Netsuite_Picklist_Value__c FROM Netsuite_Field_Mapping__mdt WHERE SFDC_Field_API_Name__c = 'Industry'];
            
            // Convert to a map for quick lookup
            Map<String, String> industryMap = new Map<String, String>();
            for (Netsuite_Field_Mapping__mdt record : mappings) {
                industryMap.put(record.SFDC_Picklist_Value__c, record.Netsuite_Picklist_Value__c);
            }
            return industryMap.containsKey(industryVertical) ? industryMap.get(industryVertical) : '';
        } catch (Exception e) {
            NileException.logException(e);
            return null;
        }
    }
    
    // Helper method to map Customer Size to corresponding values
    public static String mapCustomerSizeValue(String customerSize) {
        try{
            List<Netsuite_Field_Mapping__mdt> mappings = [SELECT SFDC_Picklist_Value__c, Netsuite_Picklist_Value__c FROM Netsuite_Field_Mapping__mdt WHERE SFDC_Field_API_Name__c = 'CustomerSegment__c'];
            
            // Convert to a map for quick lookup
            Map<String, String> sizeMap = new Map<String, String>();
            for (Netsuite_Field_Mapping__mdt record : mappings) {
                sizeMap.put(record.SFDC_Picklist_Value__c, record.Netsuite_Picklist_Value__c);
            }
            return sizeMap.containsKey(customerSize) ? sizeMap.get(customerSize) : '';
        } catch (Exception e) {
            NileException.logException(e);
            return null;
        }
    }
    
}