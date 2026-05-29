/**@@
#APEX CLASS NAME       :   UpdateCampaignMeetingCountBatchTest
#DESCRIPTION           :   This is test class for UpdateCampaignMeetingCountBatch (Apex Class).
@@**/
@IsTest
public class UpdateCampaignMeetingCountBatchTest {

    @IsTest
    static void testCampaignMeetingCountBatch() {

        User adrUser = DataFactory.createADRUser();

        System.runAs(adrUser) {

            Campaign camp = new Campaign(
                Name = 'Test Campaign',
                IsActive = true
            );
            insert camp;

            Lead l1 = new Lead(LastName = 'Lead One', Company = 'Test Co');
            Lead l2 = new Lead(LastName = 'Lead Two', Company = 'Test Co');
            Lead l3 = new Lead(LastName = 'Lead Three', Company = 'Test Co');
            insert new List<Lead>{ l1, l2, l3 };

            List<CampaignMember> cms = new List<CampaignMember>{
                new CampaignMember(CampaignId = camp.Id, LeadId = l1.Id),
                new CampaignMember(CampaignId = camp.Id, LeadId = l2.Id),
                new CampaignMember(CampaignId = camp.Id, LeadId = l3.Id)
            };
            insert cms;

            Event e1 = new Event(
                Subject = 'Discovery',
                WhoId = l1.Id,
                StartDateTime = System.now(),
                EndDateTime = System.now().addHours(1),
                Meeting_Type__c = 'Discovery / Intro Call'
            );

            Event e2 = new Event(
                Subject = 'Discovery',
                WhoId = l1.Id,
                StartDateTime = System.now(),
                EndDateTime = System.now().addHours(1),
                Meeting_Type__c = 'Discovery / Intro Call'
            );

            Event e3 = new Event(
                Subject = 'Follow Up',
                WhoId = l2.Id,
                StartDateTime = System.now(),
                EndDateTime = System.now().addHours(1),
                Meeting_Type__c = 'Follow Up Call'
            );

            insert new List<Event>{ e1, e2, e3 };

            Test.startTest();
            Database.executeBatch(new UpdateCampaignMeetingCountBatch(), 200);
            Test.stopTest();

            Campaign updatedCamp = [
                SELECT Meeting_Count__c
                FROM Campaign
                WHERE Id = :camp.Id
            ];

            System.assertEquals(
                2,
                updatedCamp.Meeting_Count__c,
                'Campaign meeting count should be 2'
            );
        }
    }
}