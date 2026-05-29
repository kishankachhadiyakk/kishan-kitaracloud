/**@@
#TRIGGER NAME          :    ContentDocumentLink
#HANDLER CLASS NAME    :    TriggerContentDocumentLinkHandler
#HELPER CLASS NAME     :    TriggerContentDocumentLinkHelper
#TEST CLASS			   :	ContentDocumentLinkTriggerTest
#DESCRIPTION           :    This trigger handles after insert events on the ContentDocumentLink object
@@**/
public class TriggerContentDocumentLinkHandler {
    private static Trigger_Settings__mdt setting;
    private static Set<String> disabledMethods = new Set<String>();

    // Load setting once
    private static void loadSetting() {
        if(setting == null){
            setting = [
                SELECT Is_Active__c, Disabled_Methods__c
                FROM Trigger_Settings__mdt
                WHERE DeveloperName = 'ContentDocumentLinkTrigger'
                LIMIT 1
            ];

            
            if(setting != null && String.isNotBlank(setting.Disabled_Methods__c)) {
                // Split by newline or semicolon
                for(String methodName : setting.Disabled_Methods__c.split('[;\\n]+')) {
                    if(!String.isBlank(methodName)) {
                        disabledMethods.add(methodName.trim().toLowerCase());
                    }
                }
            }
        }
    }

    private static Boolean isDisabled(String methodName) {
        return disabledMethods.contains(methodName.toLowerCase());
    }
    
      /**
    * Method Name      : afterInsertHandler 
    * Description      : This method handles the after insert logic for ContentDocumentLink records.
    * @param newList   : List of new ContentDocumentLink records inserted.
    **/
    public static void afterInsertHandler(List<ContentDocumentLink> newList){
        loadSetting();
        if(setting == null || !setting.Is_Active__c) return; // whole trigger OFF
        if(!isDisabled('linkQuoteFilesWithOpportunity')) {
            TriggerContentDocumentLinkHelper.linkQuoteFilesWithOpportunity(newList);
        }
        
        if(!isDisabled('linkDocusignEnvelopDocumentwithCPQquote')) {
            TriggerContentDocumentLinkHelper.linkDocusignEnvelopDocumentwithCPQquote(newList);
        }
        
    }//END OF METHOD - afterInsertHandler
}//END OF CLASS - Trigger_ContentDocumentLink_Handler