public class AccountAsyncUpdater implements Queueable, Database.AllowsCallouts {
    private List<AccountStateCompareController.UpdateDataWrapper> updateDataList;
    private String fieldName;

    public AccountAsyncUpdater(List<AccountStateCompareController.UpdateDataWrapper> updateDataList, String fieldName) {
        this.updateDataList = updateDataList;
        this.fieldName = fieldName;
    }

    public void execute(QueueableContext context) {
        try {
            Integer batchSize = 200;
            List<Account> accountsToUpdate = new List<Account>();

            for (Integer i = 0; i < updateDataList.size(); i++) {
                AccountStateCompareController.UpdateDataWrapper data = updateDataList[i];
                Account acc = new Account(Id = data.Id);
                acc.put(fieldName, data.newId);
                accountsToUpdate.add(acc);

                if (accountsToUpdate.size() == batchSize) {
                    update accountsToUpdate;
                    accountsToUpdate.clear();
                }
            }

            if (!accountsToUpdate.isEmpty()) {
                update accountsToUpdate;
            }

        } catch (Exception e) {
            NileException.logException(e);
        }
    }
}