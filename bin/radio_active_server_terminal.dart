import 'functions.dart';
import 'dart:io';
import 'package:graphene_server/graphene_server.dart';
import 'dart:typed_data';

void main(List<String> arguments) async {
  HttpServer server = await HttpServer.bind(InternetAddress.anyIPv4, 8080);
  await startServer(
    server: server,
    getHandler: GetHandler(
      handler: (arguments)async{
        return GetResponse(
          bytes: Uint8List.fromList("Hello World".codeUnits), 
          mimeType: "text/plain",
        );
      },
    ), 
    query: GrapheneQuery(
      resolver: {
        //Admin functions----------------------------------------------
        "validCredentials": (arguments)async{
          return await credentialsAreValid(password: arguments["password"]);
        },
        //Radio Operator Functions---------------------------------------          
        //Get user entries
        "getUserEntries":(arguments) async {
          return await getUserEntries(
            contestUUID: arguments["contestUUID"], 
            callSign: arguments["callSign"],
          );
        },
        //Public Functions-----------------------------------------------
        //Get contests
        "getContests":(arguments) async {
          return getContests();
        },
        //Return all data for analysis
        "fetchRecords": (arguments) async {
          return await fetchAllRecords(
            contestUUID: arguments["contestUUID"],
          );
        },
      },
    ), 
    mutations: GrapheneMutation(
      resolver: {
        //Admin functions-------------------------------------------------
        "updateAdminPassword":(arguments)async{
          return await updateAdminPassword(
            currentPassword: arguments["currentPassword"], 
            newPassword: arguments["newPassword"],
          );
        },
        "addContest":(arguments) async {
          return await addContest(
            password: arguments["password"],
            contestName: arguments["contestName"], 
            from: DateTime.parse(arguments["from"]), 
            to: DateTime.parse(arguments["to"]), 
            toleranceInMinutes: arguments["toleranceInMinutes"], 
            rules: arguments["rules"], 
            description: arguments["description"],
            rubric: arguments["rubric"],
            multipliers: arguments["multipliers"],
          );
        },
        //Modify contest
        "updateContest":(arguments) async {
          return await updateContest(
            password: arguments["password"],
            uuid: arguments["uuid"],
            contestName: arguments["contestName"], 
            from: DateTime.parse(arguments["from"]), 
            to: DateTime.parse(arguments["to"]), 
            toleranceInMinutes: arguments["toleranceInMinutes"], 
            rules: arguments["rules"], 
            description: arguments["description"],
            rubric: arguments["rubric"],
            multipliers: arguments["multipliers"],
          );
        },
        //Delete Contest
        "deleteContest":(arguments) async {
          return await deleteContest(password: arguments["password"], uuid: arguments["uuid"]);
        },
        //Radio Operator Functions----------------------------------------
        //Import Cabrillo or ADIF files
        "importFiles":(arguments) async {
          return await importFiles(
            contestUUID: arguments["contestUUID"],
            callSign: arguments["callSign"], 
            fileString: arguments["fileString"],
          );
        },
        //Create entry
        "createEntry":(arguments) async {
          return await createEntry(
            contestUUID: arguments["contestUUID"], 
            callSign: arguments["callSign"], 
            newEntry: arguments["newEntry"],
          );
        },
        //Modify Entry
        "modifyEntry":(arguments) async {
          return await updateEntry(
            entryUUID: arguments["entryUUID"], 
            contestUUID: arguments["contestUUID"], 
            updatedEntry: arguments["updatedEntry"],
          );
        },
        //Public Functions------------------------------------------------
      },
    ), 
    redirectHandler: (path){
      return null;
    },
  );
}
