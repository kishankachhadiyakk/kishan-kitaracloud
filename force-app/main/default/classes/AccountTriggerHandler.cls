public class AccountTriggerHandler {
	public static void afterUpdateHandler(List<Account> newAccounts, Map<Id, Account> oldMap) {
        Flow_Settings__c flowSettings = Flow_Settings__c.getInstance();
        
        // Check if the custom setting exists and integration is not disabled
        if(flowSettings != null && flowSettings.Disable_NetSuite_Integration__c == false) {
            AccountTriggerHelper.handleNetSuiteUpdates(newAccounts,oldMap);
        }
    }
}