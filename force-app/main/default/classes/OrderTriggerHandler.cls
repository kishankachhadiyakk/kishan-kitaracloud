/**@@
#APEX CLASS NAME  : OrderTriggerHandler
#DESCRIPTION      : This Apex class invoke from ordertrigger.
Created By        : Kishan Kachhadiya.
@@**/
public class OrderTriggerHandler {
	public static void afterUpdateHandler(List<Order> newOrder, Map<Id, Order> oldMap) {
        Flow_Settings__c flowSettings = Flow_Settings__c.getInstance();
        
        // Check if the custom setting exists and integration is not disabled
        if(flowSettings != null && flowSettings.Disable_NetSuite_Integration__c == false) {
            OrderTriggerHelper.sendAccountInNetSuite(newOrder,oldMap);
        }
    }
}