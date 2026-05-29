public class ScheduleUpdate6QAWorkStatus implements Schedulable {
    public void execute(SchedulableContext sc) {
        BatchUpdate6QAWorkStatus batch = new BatchUpdate6QAWorkStatus();
        Database.executeBatch(batch, 2000);
    }
}