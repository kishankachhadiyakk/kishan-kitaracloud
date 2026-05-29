public class ContractExpirationBatch implements Database.Batchable<SObject>, Database.Stateful {
	// ───────────────────────────────────────────────
    // Constants
    // ───────────────────────────────────────────────
    private static final String STATUS_EXPIRED    = 'Expired';
    private static final String STATUS_ACTIVATED  = 'Activated';
    private static final Integer BATCH_SIZE       = 200;

    // ───────────────────────────────────────────────
    // Stateful counters for logging
    // ───────────────────────────────────────────────
    @TestVisible private Integer totalProcessed   = 0;
    @TestVisible private Integer totalSucceeded   = 0;
    @TestVisible private Integer totalFailed      = 0;
    private List<String>         errorMessages    = new List<String>();

    // ───────────────────────────────────────────────
    // START — Query all contracts eligible to expire
    // ───────────────────────────────────────────────
    public Database.QueryLocator start(Database.BatchableContext bc) {
        Date today = Date.today();

        return Database.getQueryLocator([
            SELECT Id,
                   ContractNumber,
                   Status,
                   EndDate,
                   AccountId,
                   Account.Name,
                   OwnerId
            FROM   Contract
            WHERE  EndDate < :today
            AND    Status  = :STATUS_ACTIVATED
            ORDER BY EndDate ASC
        ]);
    }

    // ───────────────────────────────────────────────
    // EXECUTE — Process each batch of records
    // ───────────────────────────────────────────────
    public void execute(Database.BatchableContext bc, List<Contract> contracts) {

        List<Contract> contractsToUpdate = new List<Contract>();

        for (Contract con : contracts) {
            con.Status = STATUS_EXPIRED;
            contractsToUpdate.add(con);
        }

        if (!contractsToUpdate.isEmpty()) {
            // Use allOrNone = false so 1 bad record doesn't fail the whole batch
            List<Database.SaveResult> results = Database.update(contractsToUpdate, false);

            for (Integer i = 0; i < results.size(); i++) {
                totalProcessed++;

                if (results[i].isSuccess()) {
                    totalSucceeded++;
                } else {
                    totalFailed++;
                    // Capture error details for finish() logging
                    String errMsg = 'Contract Id: ' + contractsToUpdate[i].Id
                        + ' | ContractNumber: '     + contractsToUpdate[i].ContractNumber
                        + ' | Error: '              + results[i].getErrors()[0].getMessage();
                    errorMessages.add(errMsg);
                }
            }
        }
    }

    // ───────────────────────────────────────────────
    // FINISH — Log summary & send failure alert email
    // ───────────────────────────────────────────────
    public void finish(Database.BatchableContext bc) {

        System.debug('======= ContractExpirationBatch Completed =======');
        System.debug('Total Processed : ' + totalProcessed);
        System.debug('Total Succeeded : ' + totalSucceeded);
        System.debug('Total Failed    : ' + totalFailed);
    }
}