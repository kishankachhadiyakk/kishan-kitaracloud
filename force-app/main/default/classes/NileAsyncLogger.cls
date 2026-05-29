public class NileAsyncLogger implements Queueable {
    private Nilesecure_Exception_Logs__c logRecord;

    public NileAsyncLogger(Nilesecure_Exception_Logs__c logRecord) {
        this.logRecord = logRecord;
    }

    public void execute(QueueableContext context) {
        try {
            system.debug(logRecord + '= = = logRecord = = =');
            insert logRecord;
        } catch (Exception e) {
            System.debug('Failed to insert exception log: ' + e.getMessage());
        }
    }
}