/**
 * #APEX CLASS NAME  : OpportunityAsyncUpdater
 * #DESCRIPTION      : Queueable class that asynchronously updates a specified Opportunity field
 *                     based on comparison results provided by AccountStateCompareController.
 * Created By        : Kishan Kachhadiya.
 */
public class OpportunityAsyncUpdater implements Queueable, Database.AllowsCallouts {
    private List<AccountStateCompareController.UpdateDataWrapper> updateDataList;
    private String fieldName;

    public OpportunityAsyncUpdater(List<AccountStateCompareController.UpdateDataWrapper> updateDataList, String fieldName) {
        this.updateDataList = updateDataList;
        this.fieldName = fieldName;
    }

    public void execute(QueueableContext context) {
        try {
            Integer batchSize = 200;
            List<Opportunity> opportunitiesToUpdate = new List<Opportunity>();

            for (Integer i = 0; i < updateDataList.size(); i++) {
                AccountStateCompareController.UpdateDataWrapper data = updateDataList[i];

                Opportunity opp = new Opportunity(Id = data.Id);
                opp.put(fieldName, data.newId);
                opportunitiesToUpdate.add(opp);

                if (opportunitiesToUpdate.size() == batchSize) {
                    update opportunitiesToUpdate;
                    opportunitiesToUpdate.clear();
                }
            }

            if (!opportunitiesToUpdate.isEmpty()) {
                update opportunitiesToUpdate;
            }

        } catch (Exception e) {
            NileException.logException(e);
        }
    }
}