public class GmailEmailDetailsJsonParser{
	public String id;	//195fb007446592e7
	public String threadId;	//195fb007446592e7
	//public cls_labelIds[] labelIds;
	public String snippet;	//test Email! Salesforce.com
	public cls_payload payload;
	public Integer sizeEstimate;	//5234
	public String historyId;	//649494
	public String internalDate;	//1743672865000
	/*class cls_labelIds {
		public String 0;	//C 
		public String 1;	//A
		public String 2;	//T
		public String 3;	//E
		public String 4;	//G
		public String 5;	//O
		public String 6;	//R
		public String 7;	//Y
		public String 8;	//_
		public String 9;	//P
		public String 10;	//E
		public String 11;	//R
		public String 12;	//S
		public String 13;	//O
		public String 14;	//N
		public String 15;	//A
		public String 16;	//L
	}*/
	public class cls_payload {
		public String partId;	//
		public String mimeType;	//multipart/mixed
		public String filename;	//
		public cls_headers[] headers;
		public cls_body body;
		public cls_parts[] parts;
	}
	public class cls_headers {
		public String name;	//Content-Type
		public String value;	//text/plain; charset=ISO-8859-1
	}
	public class cls_body {
		public Integer size;	//29
		public String data;	//dGVzdCBFbWFpbCENCg0KU2FsZXNmb3JjZS5jb20=
	}
	public class cls_parts {
		public cls_parts[] parts;
		public String partId;	//0.0
		public String mimeType;	//text/plain
		public String filename;	//
		public cls_headers[] headers;
		public cls_body body;
	}
	public static GmailEmailDetailsJsonParser parse(String json){
		return (GmailEmailDetailsJsonParser) System.JSON.deserialize(json, GmailEmailDetailsJsonParser.class);
	}
}