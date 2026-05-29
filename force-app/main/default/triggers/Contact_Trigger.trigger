/** 
 * @@
 * #APEX CLASS NAME     : Contact_Trigger
 * Test Class			: ContactUtilTest
 * #DESCRIPTION         : Called ContactUtil's class method
 * Created by           : Kishan Kachhadiya
**/ 
trigger Contact_Trigger on Contact (after insert, after update, after delete, after undelete) {
    if (Trigger.isAfter) {
        if (Trigger.isInsert || Trigger.isUndelete) {
            Contact_Trigger_Handler.addContactToOpportunities(Trigger.new);
        }
        
        if (Trigger.isUpdate) {
            Contact_Trigger_Handler.handleAccountChange(Trigger.new, Trigger.oldMap);
        }
    }
}