/**@@
#TRIGGER NAME          :    QuoteTrigger
#HANDLER CLASS NAME    :    QuoteTriggerHandler
#HELPER CLASS NAME     :    QuoteTriggerHelper
#DESCRIPTION           :    This Trigger Used to Create Child Quote line and Location Child Quote line.  
@@**/
public class QuoteTriggerHandler { 
    /**
    * METHOD NAME     : afterUpdateHandler
    * DESCRIPTION     : Processes "After update" events for SBQQ__Quote__c.
    * PARAMETERS      : 
    *   - newQuote (List<SBQQ__Quote__c>) : List of new Quote records being updated.
    */ 
    public static void afterUpdateHandler(List<SBQQ__Quote__c> newQuotes) { 
        QuoteTriggerHelper.createChildQuoteLines(newQuotes);
        QuoteTriggerHelper.createLocationChildQuoteLines(newQuotes);
        QuoteTriggerHelper.updateServicesTier(newQuotes);
        QuoteTriggerHelper.updateQuoteLineUniqueLocations(newQuotes);
        QuoteTriggerHelper.resetOverrideLocation(newQuotes);
        QuoteTriggerHelper.checkApprovalRequired(newQuotes);
    }// END of Method - afterUpdateHandler
}// END of Class