/**@@
#APEX CLASS NAME  : CampaignMemberTriggerHelper
#DESCRIPTION      : Helper class for Campaign Member triggers that calculates and updates
*                   the number of ADR discovery meetings related to each Campaign.
#Created By       : Kishan Kacchadiya.
@@**/
public class CampaignMemberTriggerHelper {
    
    public static void updateMeetingCount(Set<Id> campaignIds) {
        try{
            Map<Id, Integer> campaignMeetingCountMap = new Map<Id, Integer>();
            
            List<CampaignMember> campaignMembers = [
                SELECT Id, CampaignId, ContactId, LeadId 
                FROM CampaignMember 
                WHERE CampaignId IN :campaignIds
            ];
            
            Set<Id> contactIds = new Set<Id>();
            Set<Id> leadIds = new Set<Id>();
            Map<Id, Id> whoIdToCampaignMap = new Map<Id, Id>();
            
            for (CampaignMember cm : campaignMembers) {
                if (cm.ContactId != null) {
                    contactIds.add(cm.ContactId);
                    whoIdToCampaignMap.put(cm.ContactId, cm.CampaignId);
                }
                if (cm.LeadId != null) {
                    leadIds.add(cm.LeadId);
                    whoIdToCampaignMap.put(cm.LeadId, cm.CampaignId);
                }
            }
            
            for (Id campaignId : campaignIds) {
                campaignMeetingCountMap.put(campaignId, 0);
            }
            
            List<Event> events = [
                SELECT Id, WhoId, CreatedBy.Profile.Name 
                FROM Event 
                WHERE (WhoId IN :contactIds OR WhoId IN :leadIds)
                AND CreatedBy.Profile.Name = 'ADR'
                AND Meeting_Type__c = 'Discovery / Intro Call'
            ];
            
            for (Event evt : events) {
                if (whoIdToCampaignMap.containsKey(evt.WhoId)) {
                    Id campaignId = whoIdToCampaignMap.get(evt.WhoId);
                    Integer currentCount = campaignMeetingCountMap.get(campaignId);
                    campaignMeetingCountMap.put(campaignId, currentCount + 1);
                }
            }
            
            List<Campaign> campaignsToUpdate = new List<Campaign>();
            for (Id campaignId : campaignMeetingCountMap.keySet()) {
                Campaign camp = new Campaign(
                    Id = campaignId,
                    Meeting_Count__c = campaignMeetingCountMap.get(campaignId)
                );
                campaignsToUpdate.add(camp);
            }
            
            if (!campaignsToUpdate.isEmpty()) {
                update campaignsToUpdate;
            }
        }catch (Exception ex){
            system.debug(ex + '===ex===');
            NileException.logException(ex);
        }
    }
}