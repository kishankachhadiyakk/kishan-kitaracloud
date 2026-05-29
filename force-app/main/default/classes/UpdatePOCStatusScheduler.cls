public class UpdatePOCStatusScheduler implements Schedulable {
    public void execute(SchedulableContext sc) {
        UpdatePOCStatusBatch batch = new UpdatePOCStatusBatch();
        Database.executeBatch(batch, 200); 
    }
}