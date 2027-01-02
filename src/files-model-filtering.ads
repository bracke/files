--  The filter bar: its text, the scope its query searches, and whether the
--  view holds recursive search results in place of the folder's listing.
package Files.Model.Filtering is

   --  Set filter text and reconcile selection. While search results are
   --  shown only the field changes: they show every match whatever is
   --  typed, so the rows, scroll and selection stand. No background read
   --  depends on the text, so the listing revision stays.
   --
   --  @param Model Model to update.
   --  @param Text New filter text.
   procedure Set_Filter
     (Model : in out Window_Model;
      Text  : String);

   --  Return the current filter text.
   --
   --  @param Model Model to inspect.
   --  @return Filter text.
   function Filter_Text
     (Model : Window_Model)
      return String;

   --  The query the search bar's choices and the typed text make together,
   --  as Files.Filter_Terms reads it.
   --
   --  @param Model Model to inspect.
   --  @return The query, "" when nothing is typed or chosen.
   function Query (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return True when the query asks nothing of an item (Is_Empty).
   function Asks_Nothing (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return What a search for the query searches, where it looks further
   --    than the shown folder; Filter_Here when it does not, or asks nothing.
   function Scope_To_Run (Model : Window_Model) return Files.UI_Types.Search_Scope;

   --  @param Model Model to inspect.
   --  @return True when the regular expression typed does not read.
   function Has_Bad_Pattern (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return True when something is typed or chosen, for Clear_Filter.
   function Can_Clear (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return What is chosen in the search bar.
   function Choices_Of (Model : Window_Model) return Files.Filter_Terms.Choices;

   --  @param Model Model to inspect.
   --  @return True when anything in the search bar is not as it starts.
   function Is_Narrowed (Model : Window_Model) return Boolean;

   --  Choose in the search bar; the shown folder's items follow, as with
   --  Set_Filter. Does not itself run a search.
   --
   --  @param Model Model to update.
   --  @param Choice What is chosen now.
   procedure Choose (Model : in out Window_Model; Choice : Files.Filter_Terms.Choices);

   --  @param Model Model to inspect.
   --  @return The word after the filter's label:, "" when it has none.
   function Label_Asked (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return Whether the filter asks for what the settings keep about a
   --    path, its label or its note, which Sync_Label hands it.
   function Asks_Kept (Model : Window_Model) return Boolean;

   --  Note which paths have the label the filter asks for, before each
   --  window step and snapshot while it asks for one; nothing changes when
   --  the label and the settings' labels are those noted.
   --
   --  @param Model Model to update.
   --  @param Settings Settings that hold the labels.
   --  @param Label The label Label_Asked names, No_Label for none, which no
   --    item has.
   procedure Sync_Label
     (Model    : in out Window_Model;
      Settings : Files.Settings.Settings_Model;
      Label    : Files.Preference_Types.Color_Label);

   --  Clear the current filter text and the search bar's choices. Resets the search scope to Filter_Here and
   --  drops any recorded search-results state.
   --
   --  @param Model Model to update.
   procedure Clear_Filter
     (Model : in out Window_Model);

   --  Return the active scope of the shared filter-bar query.
   --
   --  @param Model Model to inspect.
   --  @return Current search scope.
   function Search_Scope_Of
     (Model : Window_Model)
      return Files.UI_Types.Search_Scope;

   --  Return whether the current view holds recursive search results rather than
   --  a plain directory listing.
   --
   --  @param Model Model to inspect.
   --  @return True when search results are shown.
   function Search_Results_Are_Active
     (Model : Window_Model)
      return Boolean;

   --  Return the query the search results shown answer: what they are
   --  searched again for, whatever the filter field holds since.
   --
   --  @param Model Model to inspect.
   --  @return The results' query, or "" when no search results are shown.
   function Search_Query
     (Model : Window_Model)
      return String;

   --  Record that the current view now holds recursive search results for the
   --  given scope and query. Used by the name and content search operations.
   --
   --  @param Model Model to update.
   --  @param Scope Scope that produced the results.
   --  @param Query Query they answer.
   procedure Note_Search_Results
     (Model : in out Window_Model;
      Scope : Files.UI_Types.Search_Scope;
      Query : String);

   --  Note that the background read just set (Jobs.Set_Background_Refresh)
   --  is the search for the results shown, which adds to them as it goes on
   --  (Add_Found) until that read is replaced or cancelled.
   --
   --  @param Model Model showing search results.
   procedure Note_Search_Running (Model : in out Window_Model);

   --  Note that the search for the results shown was ended before it had
   --  looked everywhere, until other results or a folder are shown.
   --
   --  @param Model Model showing search results.
   procedure Note_Search_Stopped (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return True while the search for the results shown goes on.
   function Search_Is_Running (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return True when the results shown are those of a stopped search.
   function Search_Was_Stopped (Model : Window_Model) return Boolean;

   --  Note how much the search for the results shown looked at.
   --
   --  @param Model Model showing search results.
   --  @param Count How many files and folders it looked at.
   procedure Note_Looked_At (Model : in out Window_Model; Count : Natural);

   --  Whether the search for the results shown looked at so much that
   --  an operation among them reads what is shown again, not searches again.
   --
   --  @param Model Model to inspect.
   --  @return True past 100,000 files and folders.
   function Search_Was_Wide (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return How often Add_Found was called since the search began.
   function Batches_Added (Model : Window_Model) return Natural;

   --  Add what a search still going on has found to the results shown, in
   --  their order; the selection stays on the same files.
   --
   --  @param Model Model showing search results.
   --  @param Items The items found, none of them shown yet.
   procedure Add_Found
     (Model : in out Window_Model;
      Items : Files.Items.Item_Vectors.Vector);

   --  @param Model Model to inspect.
   --  @return The results shown, in their order.
   function Results (Model : Window_Model) return Files.Items.Item_Vectors.Vector;

   --  Keep the results as the search found them, before they are read again:
   --  under the paths they have by now, with those deleted meanwhile, which
   --  an Undo brings back.
   --
   --  @param Model Model showing search results.
   --  @param Items The results; they go as another search starts.
   procedure Keep_Results
     (Model : in out Window_Model;
      Items : Files.Items.Item_Vectors.Vector);

   --  @param Model Model to inspect.
   --  @return What Keep_Results kept.
   function Kept_Results (Model : Window_Model) return Files.Items.Item_Vectors.Vector;

   --  Where a content search found something, and that a result lies in a
   --  hidden folder, is the search's to say: carry it over from the results
   --  kept (Keep_Results) to the same files read again.
   --
   --  @param Model Model showing search results.
   --  @param Items The files read again, updated.
   procedure Keep_Found_Places
     (Model : Window_Model;
      Items : in out Files.Items.Item_Vectors.Vector);

   --  Drop any recorded search-results state and reset the scope to Filter_Here,
   --  leaving the loaded items untouched so the caller can restore the directory.
   --
   --  @param Model Model to update.
   procedure Clear_Search_Results
     (Model : in out Window_Model);

end Files.Model.Filtering;
