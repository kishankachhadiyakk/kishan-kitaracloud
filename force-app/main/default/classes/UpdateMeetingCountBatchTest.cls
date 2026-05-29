/**@@
#APEX CLASS NAME       :   UpdateMeetingCountBatchTest
#DESCRIPTION           :   This is test class for UpdateMeetingCountBatch (Apex Class).
@@**/
@isTest
public class UpdateMeetingCountBatchTest {

    @isTest
    static void testMeetingCountBatch() {

        User adrUser = DataFactory.createADRUser();

        System.runAs(adrUser) {

            Lead l1 = new Lead(LastName='Lead One', Company='Test Co');
            Lead l2 = new Lead(LastName='Lead Two', Company='Test Co');
            Lead l3 = new Lead(LastName='Lead Three', Company='Test Co');
            insert new List<Lead>{ l1, l2, l3 };

            Event e1 = new Event(
                Subject = 'Test',
                WhoId = l1.Id,
                StartDateTime = System.now(),
                EndDateTime = System.now().addHours(1),
                Meeting_Type__c = 'Discovery / Intro Call'
            );

            Event e2 = new Event(
                Subject = 'Test',
                WhoId = l1.Id,
                StartDateTime = System.now(),
                EndDateTime = System.now().addHours(1),
                Meeting_Type__c = 'Discovery / Intro Call'
            );

            Event e3 = new Event(
                Subject = 'Test',
                WhoId = l2.Id,
                StartDateTime = System.now(),
                EndDateTime = System.now().addHours(1),
                Meeting_Type__c = 'Follow Up Call'
            );

            insert new List<Event>{ e1, e2, e3 };

            Test.startTest();
            Database.executeBatch(new UpdateMeetingCountBatch(), 200);
            Test.stopTest();

            Lead updatedL1 = [SELECT Meeting_Count__c FROM Lead WHERE Id = :l1.Id];
            Lead updatedL2 = [SELECT Meeting_Count__c FROM Lead WHERE Id = :l2.Id];
            Lead updatedL3 = [SELECT Meeting_Count__c FROM Lead WHERE Id = :l3.Id];

            System.assertEquals(2, updatedL1.Meeting_Count__c);
            System.assertEquals(0, updatedL2.Meeting_Count__c);
            System.assertEquals(0, updatedL3.Meeting_Count__c);
        }
    }
}