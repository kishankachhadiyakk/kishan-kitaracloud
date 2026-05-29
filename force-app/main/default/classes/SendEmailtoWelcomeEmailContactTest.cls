/**@@
#APEX CLASS NAME       :   SendEmailtoWelcomeEmailContactTest
#DESCRIPTION           :   This is test class for SendEmailtoWelcomeEmailContact (Apex Class).
@@**/
@isTest
public class SendEmailtoWelcomeEmailContactTest {

    @isTest
    public static void testSendEmailSuccess() {
        Contact contactObj = new Contact(
            FirstName = 'TestFirst', 
            LastName = 'TestLast',
            Email = 'all@solvdllc.com'
        );
        insert contactObj;

        User testUser = new User(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'test.user' + System.currentTimeMillis() + '@example.com',
            Username = 'test.user' + System.currentTimeMillis() + '@example.com',
            Alias = 'tuser',
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1].Id,
            LanguageLocaleKey = 'en_US'
        );
        insert testUser;

        Account accObj = DataFactory.createAccount();

        Opportunity oppObj = DataFactory.createOpportunity(accObj);
        oppObj.OwnerId = testUser.Id;
        update oppObj;

        User oppOwner = [SELECT Id, Email FROM User WHERE Id = :oppObj.OwnerId LIMIT 1];

       String ccAddress = 'cc1@example.com';
        String ccAddress1 = testUser.Email;
        String senderAddress = 'sender@nilesecure.com';
        String emailTemplateName = 'Closed Won Opp Welcome Email';
        String contactId = contactObj.Id;
        String opportunityId = oppObj.Id;

        Test.startTest();
        SendEmailtoWelcomeEmailContact.sendEmailtocontact(
            ccAddress,
            ccAddress1,
            senderAddress,
            emailTemplateName,
            contactId,
            opportunityId
        );

        Test.stopTest();

        Opportunity updatedOpp = [SELECT welcomeEmailTimestamp__c FROM Opportunity WHERE Id = :oppObj.Id];
		System.assertNotEquals(null, updatedOpp.welcomeEmailTimestamp__c, 'Timestamp should be set');    }
}