with Files.Jobs.Process;

--  What the suite reaches of Files.Jobs.Context that is not part of its
--  interface.
package Files.Jobs.Context.Testing is

   --  Clean_Stages over Job's transport, under the lease Job holds on it;
   --  nothing for a session not reserved.
   --  @param Job The session whose stage records are cleaned.
   procedure Clean_Session_Stages (Job : Files.Jobs.Process.Session);

   --  Record a published file or directory in the journal
   --  (Files.Jobs.Context.Record_Created), its identity read now.
   --
   --  @param Destination Published complete file or directory.
   --  @param Source Source pathname, or empty for archives and extraction.
   procedure Record_Created (Destination : String; Source : String := "");

   --  Record a published output with the identity captured in staging.
   --
   --  @param Destination Published complete output pathname.
   --  @param Source Source pathname, or empty for archives and extraction.
   --  @param Identity Identity captured in private staging; empty fails closed.
   procedure Record_Created (Destination, Source, Identity : String);
end Files.Jobs.Context.Testing;
