public class GmailEmailListJasonParser{
	public cls_messages[] messages;
	public Integer resultSizeEstimate;	//20
	public class cls_messages {
		public String id;	//1961926b97603245
		public String threadId;	//1961926b97603245
	}
	public static GmailEmailListJasonParser parse(String json){
		return (GmailEmailListJasonParser) System.JSON.deserialize(json, GmailEmailListJasonParser.class);
	}
}