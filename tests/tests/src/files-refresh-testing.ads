with Files.File_System.Search;
--  Test-only mutation helpers for the background-refresh wire format.
package Files.Refresh.Testing is
   --  Expose the production refresh-path invariant to regression tests.
   --  @param Root Requested directory, or empty for Recent.
   --  @param Previous_Path Path retained in the prior directory signature.
   --  @param Recent Whether the request represents the synthetic Recent view.
   --  @return True when the path fields form a valid refresh request.
   function Request_Paths_Are_Valid
     (Root, Previous_Path : String;
      Recent              : Boolean) return Boolean;

   --  Replace only the encoded status flags in an otherwise valid result.
   --  @param Path Result record to modify.
   --  @param Success Replacement success flag.
   --  @param Reloaded Replacement reload flag.
   procedure Replace_Result_Flags
     (Path     : String;
      Success  : Boolean;
      Reloaded : Boolean);

   --  The wrapping count of background reads Advance dropped unshown.
   --  @return Files.Refresh.Dropped_Reads.
   function Dropped_Reads return Natural;

   --  The wrapping count of background reads Advance collected failed.
   --  @return Files.Refresh.Failed_Reads.
   function Failed_Reads return Natural;

   --  The wrapping count of background reads Start launched.
   --  @return Files.Refresh.Reads_Started.
   function Reads_Started return Natural;

   --  The wrapping count of listings Reinstall_Listing installed.
   --  @return Files.Refresh.Listings_Installed.
   function Listings_Installed return Natural;

   --  Whether a finished read still answers the view Model shows.
   --  @return Files.Refresh.Answers_View.
   --  @param Model The window the read was for.
   --  @param Settings The settings in force now.
   --  @param Root The folder the read was of ("" for Recent).
   --  @param Recent Whether it read the Recent view.
   --  @param Context_Revision The listing revision it was asked at.
   --  @param Read_Settings The settings it read with.
   --  @param Searched The scope it searched again.
   --  @param Query The query it searched for.
   function Answers_View
     (Model            : Files.Model.Window_Model;
      Settings         : Files.Settings.Settings_Model;
      Root             : String;
      Recent           : Boolean;
      Context_Revision : Natural;
      Read_Settings    : Files.Settings.Settings_Model;
      Searched         : Files.UI_Types.Search_Scope;
      Query            : String) return Boolean;

   --  Files.Refresh's private Publish_Batch, into the running search of Model.
   --
   --  @param Model The window searching.
   --  @param Index Which batch it is, counted from 1.
   --  @param Items The items found.
   procedure Publish_Batch
     (Model : Files.Model.Window_Model;
      Index : Positive;
      Items : Files.Items.Item_Vectors.Vector);

   --  Files.Refresh's private Search_View: the search a view shows, made at once.
   --
   --  @param Root The folder searched.
   --  @param Query What is asked for.
   --  @param Scope Search by name or by content.
   --  @param Settings Settings model used for directory classification.
   --  @return What was found, with its notice.
   function Search_View
     (Root     : String;
      Query    : String;
      Scope    : Files.UI_Types.Tree_Search_Scope;
      Settings : Files.Settings.Settings_Model) return Files.File_System.Search.Folder_Search_Result;

end Files.Refresh.Testing;
