/** 
 * @@
 * #APEX CLASS NAME     : Contact_Trigger_Handler
 * Test Class			: ContactUtilTest
 * #DESCRIPTION         : Called ContactUtil's class method
 * Created by           : Kishan Kachhadiya
**/ 
public class Contact_Trigger_Handler {
     public static void addContactToOpportunities(List<Contact> newContacts) {
        ContactUtil.addContactToOpportunities(newContacts);
    }
    
    // When Contact's Account changes
    public static void handleAccountChange(List<Contact> newContacts, Map<Id, Contact> oldMap) {
        ContactUtil.handleAccountChange(newContacts, oldMap);
    }
}