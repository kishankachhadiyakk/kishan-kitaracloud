/**@@
#TRIGGER NAME          :    ContentDocumentLink
#HANDLER CLASS NAME    :    TriggerContentDocumentLinkHandler
#HELPER CLASS NAME     :    TriggerContentDocumentLinkHelper
#TEST CLASS			   :	ContentDocumentLinkTriggerTest
#DESCRIPTION           :    This trigger handles after insert events on the ContentDocumentLink object
@@**/
trigger ContentDocumentLinkTrigger on ContentDocumentLink (after insert) {
  if(trigger.isAfter){
        if(Trigger.isInsert){
           TriggerContentDocumentLinkHandler.afterInsertHandler(trigger.new); 
        } 
    }
}
//END OF TRIGGER - ContentDocumentLinkTrigger