public without sharing class FieldHistoryTrackerQueueable implements Queueable {
    private Map<Id, Map<String, Object>> recordData;
    private String objectApiName;
    private String baseTitle;
    private Integer monthWindow;
    
    public FieldHistoryTrackerQueueable(
        Map<Id, Map<String, Object>> recordData,
        String objectApiName,
        String baseTitle,
        Integer monthWindow
    ) {
        this.recordData = recordData;
        this.objectApiName = objectApiName;
        this.baseTitle = baseTitle;
        this.monthWindow = monthWindow;
    }
    
    public void execute(QueueableContext context) {
        try {
            Date today = Date.today();
            
            Map<Id, Attachment> recordToExistingAttachment = new Map<Id, Attachment>();
            Map<Id, Map<String, Object>> recordToExistingData = new Map<Id, Map<String, Object>>();
            
            // Fetch existing attachments
            for (Attachment att : [
                SELECT Id, ParentId, Name, Body, CreatedDate 
                FROM Attachment 
                WHERE ParentId IN :recordData.keySet()
            ]) {
                Date expiry = att.CreatedDate.date().addMonths(monthWindow).toStartOfMonth().addDays(-1);
                if (today <= expiry && att.Name != null && att.Name.startsWith(objectApiName + '_Change_Log_')) {
                    if (!recordToExistingAttachment.containsKey(att.ParentId)) {
                        recordToExistingAttachment.put(att.ParentId, att);
                        try {
                            String content = att.Body.toString();
                            if (String.isNotBlank(content)) {
                                Map<String, Object> existing = (Map<String, Object>) JSON.deserializeUntyped(content);
                                recordToExistingData.put(att.ParentId, existing);
                            }
                        } catch (Exception e) {
                            System.debug('Failed to parse existing attachment body: ' + e.getMessage());
                            // If it fails, we'll just overwrite
                        }
                    }
                }
            }
            
            List<Attachment> attachmentsToUpsert = new List<Attachment>();
            
            for (Id recordId : recordData.keySet()) {
                Map<String, Object> incomingChanges = recordData.get(recordId);
                Map<String, Object> existingChanges = recordToExistingData.get(recordId);
                
                Map<String, Object> merged = mergeChanges(existingChanges, incomingChanges);
                Blob body = Blob.valueOf(JSON.serialize(merged));
                
                Attachment existingAtt = recordToExistingAttachment.get(recordId);
                if (existingAtt != null) {
                    existingAtt.Body = body;
                    attachmentsToUpsert.add(existingAtt);
                } else {
                    attachmentsToUpsert.add(new Attachment(
                        Name = baseTitle + '.txt',
                        Body = body,
                        ParentId = recordId,
                        ContentType = 'text/plain'
                    ));
                }
            }
            
            if (!attachmentsToUpsert.isEmpty()) {
                try {
                    upsert attachmentsToUpsert;
                } catch (Exception ex) {
                    System.debug('Error upserting attachments: ' + ex.getMessage());
                    // Optionally log or throw
                }
            }
        } catch (Exception e) {
            NileException.logException(e);
            System.debug('Critical error in FieldHistoryTrackerQueueable execution: ' + e.getMessage());
            throw e; 
        }
    }
    
    private static Map<String, Object> mergeChanges(Map<String, Object> existingData, Map<String, Object> newChanges) {
        try {
            if (existingData == null) {
                existingData = new Map<String, Object>();
            }
            
            Map<String, Object> updatedSection;
            if (existingData.containsKey('Updated')) {
                updatedSection = (Map<String, Object>) existingData.get('Updated');
            } else {
                updatedSection = new Map<String, Object>();
                existingData.put('Updated', updatedSection);
            }
            
            for (String field : newChanges.keySet()) {
                List<Map<String, Object>> changes = (List<Map<String, Object>>) newChanges.get(field);
                if (updatedSection.containsKey(field)) {
                    ((List<Object>) updatedSection.get(field)).addAll(changes);
                } else {
                    updatedSection.put(field, changes);
                }
            }
            
            return existingData;
            
        } catch (Exception e) {
            NileException.logException(e);
            throw e; 
        }
    }
}