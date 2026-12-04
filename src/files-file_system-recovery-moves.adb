with Ada.Directories;
with Ada.Strings.Unbounded;
with Files.Diagnostics;
with Files.File_System.Copying;
with Files.File_System.Support;
with Files.IO.Errors;
with Hostkit.Fs;

package body Files.File_System.Recovery.Moves is

   --  @param Outcome A refused no-replace move.
   --  @return True when a copy and delete may stand in for the rename.
   function Copy_May_Replace_Move (Outcome : Hostkit.Fs.Move_Outcome) return Boolean is
     (Outcome in Hostkit.Fs.Move_Cross_Device | Hostkit.Fs.Move_Unsupported);

   --  Remove a copied move's source atomically before recursive cleanup.
   --  @param Path Source whose complete destination copy has been published.
   --  @param Expected Identity and revision snapshot captured before copying.
   --  @param Fallback_Key Error key for a failure with no more specific cause.
   --  @param Set_Aside Set when the source had changed since the copy and
   --    could not be put back: it is then only in its recovery stage, still
   --    registered, and the caller must keep its copy.
   --  @param Cancel What stops its checks: the job's cancellation unless
   --    given another, null for none.
   --  @return Failure leaves the source at its pathname unless Set_Aside;
   --    success vacates its pathname.
   function Remove_Move_Source
     (Path         : String;
      Expected     : Support.Source_Snapshot;
      Fallback_Key : String;
      Set_Aside    : out Boolean;
      Cancel       : Cancellation_Check := Job_Cancelled) return Mutation_Result;

   use Ada.Strings.Unbounded;
   use Files.File_System.Support;

   function Remove_Move_Source
     (Path         : String;
      Expected     : Support.Source_Snapshot;
      Fallback_Key : String;
      Set_Aside    : out Boolean;
      Cancel       : Cancellation_Check := Job_Cancelled) return Mutation_Result
   is separate;

   function Move_By_Copy
     (Source, Destination : String;
      Fallback_Key        : String;
      Identity, Revision  : out Files.Types.UString;
      Copy_Kept           : out Boolean;
      Cancel              : Cancellation_Check := Job_Cancelled;
      Batch               : Files.Jobs.Copy_Context.Session := Files.Jobs.Copy_Context.Empty_Session;
      If_Source_Stays     : Unremoved_Source_Rule := Take_Copy_Back;
      After_Copy          : Copy_Hook := null;
      Expected_Identity   : String := "")
      return Mutation_Result
   is separate;

   function Move_Or_Copy
     (Source, Destination : String;
      Fallback_Key        : String;
      Route               : out Move_Route;
      Identity, Revision  : out Files.Types.UString;
      Copy_Kept           : out Boolean;
      Cancel              : Cancellation_Check := Job_Cancelled;
      Batch               : Files.Jobs.Copy_Context.Session := Files.Jobs.Copy_Context.Empty_Session;
      If_Source_Stays     : Unremoved_Source_Rule := Take_Copy_Back;
      After_Copy          : Copy_Hook := null;
      Expected_Identity   : String := "")
      return Mutation_Result
   is separate;

end Files.File_System.Recovery.Moves;
