package body Files.Jobs.Context.Testing is

   procedure Clean_Session_Stages (Job : Files.Jobs.Process.Session) renames Files.Jobs.Context.Clean_Session_Stages;

   procedure Record_Created (Destination : String; Source : String := "")
     renames Files.Jobs.Context.Record_Created;

   procedure Record_Created (Destination, Source, Identity : String) renames Files.Jobs.Context.Record_Created;
end Files.Jobs.Context.Testing;
