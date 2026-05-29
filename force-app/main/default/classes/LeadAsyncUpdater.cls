public class LeadAsyncUpdater implements Queueable, Database.AllowsCallouts {
    private List<AccountStateCompareController.UpdateDataWrapper> updateDataList;
    private String fieldName;

    public LeadAsyncUpdater(List<AccountStateCompareController.UpdateDataWrapper> updateDataList, String fieldName) {
        this.updateDataList = updateDataList;
        this.fieldName = fieldName;
    }

    public void execute(QueueableContext context) {
        try {
            Integer batchSize = 200;
            List<Lead> leadsToUpdate = new List<Lead>();

            for (Integer i = 0; i < updateDataList.size(); i++) {
                AccountStateCompareController.UpdateDataWrapper data = updateDataList[i];

                Lead lead = new Lead(Id = data.Id);
                lead.put(fieldName, data.newId);
                leadsToUpdate.add(lead);

                if (leadsToUpdate.size() == batchSize) {
                    update leadsToUpdate;
                    leadsToUpdate.clear();
                }
            }

            if (!leadsToUpdate.isEmpty()) {
                update leadsToUpdate;
            }

        } catch (Exception e) {
            NileException.logException(e);
        }
    }
}