/**
 * Batch class to update Meeting_Count__c on Campaign
 * Counts events from both Lead and Contact Campaign Members
 * Created by ADR profile users with Meeting_Type__c = 'Discovery/Intro Call'
 */
public class UpdateCampaignMeetingCountBatch implements Database.Batchable<SObject>, Database.Stateful {
    
    public Database.QueryLocator start(Database.BatchableContext bc) {
        // Query all campaigns that have campaign members
        return Database.getQueryLocator(
            'SELECT Id FROM Campaign WHERE (NumberOfLeads > 0 OR NumberOfContacts > 0)'
        );
    }
    
    public void execute(Database.BatchableContext bc, List<Campaign> scope) {
        Set<Id> campaignIds = new Set<Id>();
        for (Campaign c : scope) {
            campaignIds.add(c.Id);
        }
        
        // Get all ADR users
        Set<Id> adrUserIds = new Set<Id>();
        for (User u : [
            SELECT Id
            FROM User
            WHERE Profile.Name = 'ADR'
        ]) {
            adrUserIds.add(u.Id);
        }
        
        if (adrUserIds.isEmpty()) {
            // No ADR users found, set all counts to 0
            List<Campaign> campaignsToUpdate = new List<Campaign>();
            for (Campaign c : scope) {
                c.Meeting_Count__c = 0;
                campaignsToUpdate.add(c);
            }
            update campaignsToUpdate;
            return;
        }
        
        // Get Campaign Members for both Leads and Contacts
        Map<Id, Set<Id>> campaignToWhoIds = new Map<Id, Set<Id>>();
        Set<Id> whoIds = new Set<Id>();
        
        for (CampaignMember cm : [
            SELECT CampaignId, LeadId, ContactId
            FROM CampaignMember
            WHERE CampaignId IN :campaignIds
        ]) {
            Id whoId = null;
            
            // Check for Lead
            if (cm.LeadId != null) {
                whoId = cm.LeadId;
            }
            // Check for Contact
            else if (cm.ContactId != null) {
                whoId = cm.ContactId;
            }
            
            // Add to tracking maps
            if (whoId != null) {
                whoIds.add(whoId);
                
                if (!campaignToWhoIds.containsKey(cm.CampaignId)) {
                    campaignToWhoIds.put(cm.CampaignId, new Set<Id>());
                }
                campaignToWhoIds.get(cm.CampaignId).add(whoId);
            }
        }
        
        if (whoIds.isEmpty()) {
            // No campaign members found, set all counts to 0
            List<Campaign> campaignsToUpdate = new List<Campaign>();
            for (Campaign c : scope) {
                c.Meeting_Count__c = 0;
                campaignsToUpdate.add(c);
            }
            update campaignsToUpdate;
            return;
        }
        
        // Count events per WhoId (Lead or Contact)
        Map<Id, Integer> whoEventCount = new Map<Id, Integer>();
        for (Event ev : [
            SELECT WhoId
            FROM Event
            WHERE WhoId IN :whoIds
            AND Meeting_Type__c = 'Discovery / Intro Call'
            AND CreatedById IN :adrUserIds
        ]) {
            whoEventCount.put(
                ev.WhoId,
                (whoEventCount.containsKey(ev.WhoId) ? whoEventCount.get(ev.WhoId) : 0) + 1
            );
        }
        
        // Calculate total count per campaign and update
        List<Campaign> campaignsToUpdate = new List<Campaign>();
        for (Campaign c : scope) {
            Integer total = 0;
            
            if (campaignToWhoIds.containsKey(c.Id)) {
                for (Id whoId : campaignToWhoIds.get(c.Id)) {
                    total += whoEventCount.containsKey(whoId) ? whoEventCount.get(whoId) : 0;
                }
            }
            
            c.Meeting_Count__c = total;
            campaignsToUpdate.add(c);
        }
        
        if (!campaignsToUpdate.isEmpty()) {
            update campaignsToUpdate;
        }
    }
    
    public void finish(Database.BatchableContext bc) {
        System.debug('Campaign Meeting Count Batch Completed');
        
        // Optional: Send completion email
        AsyncApexJob job = [
            SELECT Id, Status, NumberOfErrors, JobItemsProcessed, TotalJobItems, CreatedBy.Email
            FROM AsyncApexJob
            WHERE Id = :bc.getJobId()
        ];
        
        System.debug('Job Status: ' + job.Status);
        System.debug('Records Processed: ' + job.JobItemsProcessed);
        System.debug('Total Batches: ' + job.TotalJobItems);
    }
}