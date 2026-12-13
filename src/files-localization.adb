with Files.Diagnostics;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Containers.Vectors;
with Ada.Strings;
with Ada.Strings.Hash;

with Messages.Arguments;
with Messages.Result;

with Files.IO.Fs_Primitives;
with Files.Resources;

with Humanize.Catalogs;
with I18N.Data_Store;
with I18N.Locales;
with Files.Text_Case;

with Files.Localization.Locales;

package body Files.Localization is
   use Ada.Strings.Unbounded;
   use type Messages.Result.Render_Status;

   package String_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Natural,
      Element_Type => Unbounded_String);

   Runtime     : aliased Messages.Runtime.Instance;
   Initialized : Boolean := False;
   Available   : Boolean := False;
   Loaded_Locales : String_Vectors.Vector;
   Humanize_Loaded : Boolean := False;

   --  Text is asked per listed item and from every label of every snapshot
   --  rebuild (hover included), so it memoizes the two costly steps. Like the
   --  rest of this package's state the memos are main-thread only: a task
   --  must not call Text (see Files.Jobs.Scavenger).

   --  Rendered text by effective locale and key. A render depends only on the
   --  catalogs loaded into Runtime, so Load_Locale empties it whenever it
   --  loads another; it is also emptied past Max_Cached_Texts, which bounds a
   --  caller that passes ever-new keys.
   package Text_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => String,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   Max_Cached_Texts : constant := 16_384;
   Text_Cache       : Text_Maps.Map;

   function System_Locale return String renames Locales.System_Locale;
   function System_Time_Locale return String renames Locales.System_Time_Locale;
   function System_Number_Locale return String renames Locales.System_Number_Locale;
   procedure Reread_Locale_Environment renames Locales.Reread_Locale_Environment;
   function Normalize_Locale (Value : String) return String renames Locales.Normalize_Locale;
   function Posix_Locale_Of (Tag : String) return String renames Locales.Posix_Locale_Of;
   function Modifier_Of_Script (Script : String) return String renames Locales.Modifier_Of_Script;

   function Uncached_Text
     (Key              : String;
      Effective_Locale : String)
      return String;
   function Render_In
     (Item   : Messages.Runtime.Runtime;
      Key    : String;
      Locale : String)
      return String;
   function Catalog_Path return String;
   function Locale_Catalog_Path (Locale : String) return String;
   function Locale_Loaded (Locale : String) return Boolean;
   procedure Load_Locale (Locale : String);
   procedure Ensure_Initialized;

   function Layout_Is_Right_To_Left return Boolean is
     (I18N.Locales.Is_Right_To_Left (System_Locale));

   function Catalog_Path return String is
   begin
      return Files.Resources.Share_Path ("files.catalog");
   end Catalog_Path;

   procedure Locate_Locale_Data is
      Directory : constant String := Files.Resources.Share_Path ("i18n");
   begin
      --  refusal-safe: a data folder not seen is left to i18n's own search.
      if Directory /= "" and then Files.IO.Fs_Primitives.Exists (Directory) then
         I18N.Data_Store.Configure_Data_Dir (Directory);
      end if;
   end Locate_Locale_Data;

   function Locale_Catalog_Path (Locale : String) return String is
   begin
      return Files.Resources.Share_Path
        ("locales/files-" & Locale & ".catalog");
   end Locale_Catalog_Path;

   function Locale_Loaded (Locale : String) return Boolean is
   begin
      for Item of Loaded_Locales loop
         if To_String (Item) = Locale then
            return True;
         end if;
      end loop;

      return False;
   end Locale_Loaded;

   function Load_Locale_Shard
     (Item : in out Messages.Runtime.Runtime;
      Path : String)
      return Boolean
   is
      use type Messages.Runtime.Load_Status;
      Shard : Messages.Runtime.Load_Result;
   begin
      --  Not Load: a strict load that fails leaves the whole runtime invalid.
      Messages.Runtime.Load_File (Item, Path, Shard);
      if Shard.Status /= Messages.Runtime.Loaded then
         Files.Diagnostics.Trace
           ("Files.Localization", "locale_catalog_skipped=" & Path & ",status=" & Shard.Status'Image);
         return False;
      end if;
      return True;
   end Load_Locale_Shard;

   procedure Load_Locale (Locale : String) is
      Normalized : constant String := Normalize_Locale (Locale);
      Path       : constant String := Locale_Catalog_Path (Normalized);
   begin
      if not Available or else Locale_Loaded (Normalized) then
         return;
      end if;

      --  refusal-safe: a catalog not seen is not loaded, and its texts fall
      --  back to the default locale's, as an unreadable one's do.
      if Files.IO.Fs_Primitives.Exists (Path) then
         declare
            Loaded : constant Boolean := Load_Locale_Shard (Runtime, Path);
            pragma Unreferenced (Loaded);
         begin
            null;
         end;
      end if;
      --  humanize's phrases in this locale's language too, beside its defaults.
      if Humanize_Loaded then
         declare
            use type Messages.Runtime.Load_Status;
            Phrases : Messages.Runtime.Load_Result;
         begin
            --  A failed load leaves the runtime as it was: humanize keeps its
            --  default wording for this language.
            Humanize.Catalogs.Load_Phrases (Runtime, Phrases, Normalized);
            if Phrases.Status /= Messages.Runtime.Loaded then
               Files.Diagnostics.Trace
                 ("Files.Localization",
                  "humanize_phrases_skipped=" & Normalized & ",status=" & Phrases.Status'Image);
            end if;
         end;
      end if;

      Loaded_Locales.Append (To_Unbounded_String (Normalized));
      --  The new catalog may answer what an earlier render fell back on.
      Text_Cache.Clear;

      --  Then its parent, one subtag less (sr-Latn-RS, sr-Latn, sr), as the
      --  runtime falls back when it renders.
      for Index in reverse Normalized'Range loop
         if Normalized (Index) = '-' then
            Load_Locale (Normalized (Normalized'First .. Index - 1));
            exit;
         end if;
      end loop;
   end Load_Locale;

   procedure Ensure_Initialized is
   begin
      if not Initialized then
         Messages.Runtime.Initialize (Runtime, Catalog_Path);
         Available := Messages.Runtime.Is_Valid (Runtime);
         Initialized := True;
         --  humanize's own messages, beside files' catalog in one runtime.
         if Available then
            declare
               use type Messages.Runtime.Load_Status;
               Result : Messages.Runtime.Load_Result;
            begin
               --  No phrase translations yet: Load_Locale adds each locale's
               --  language as files first renders in it.
               Humanize.Catalogs.Load_Defaults (Runtime, Result, Locale => "en");
               --  Without them humanize answers a non-Ok status, and the
               --  callers keep files' own wording.
               Humanize_Loaded := Result.Status = Messages.Runtime.Loaded;
            end;
         end if;
         Load_Locale (System_Locale);
         Load_Locale (System_Time_Locale);
         Load_Locale (System_Number_Locale);
      end if;
   end Ensure_Initialized;

   function Text
     (Key    : String;
      Locale : String := "")
      return String
   is
      Effective_Locale : constant String :=
        (if Locale'Length = 0 then System_Locale else Normalize_Locale (Locale));
      --  A locale is a short identifier (Normalize_Locale), never a NUL.
      Cache_Key : constant String := Effective_Locale & ASCII.NUL & Key;
      Found     : constant Text_Maps.Cursor := Text_Cache.Find (Cache_Key);
   begin
      --  A hit was rendered after this locale was loaded and before any later
      --  load (which empties the cache), so it is what a render would give now.
      if Text_Maps.Has_Element (Found) then
         return Text_Maps.Element (Found);
      end if;

      Ensure_Initialized;
      Load_Locale (Effective_Locale);

      declare
         Rendered : constant String := Uncached_Text (Key, Effective_Locale);
      begin
         if Natural (Text_Cache.Length) >= Max_Cached_Texts then
            Text_Cache.Clear;
         end if;
         Text_Cache.Include (Cache_Key, Rendered);
         return Rendered;
      end;
   end Text;

   function Uncached_Text
     (Key              : String;
      Effective_Locale : String)
      return String is
   begin
      Ensure_Initialized;
      return (if Available then Regional_Text (Runtime, Key, Effective_Locale) else Key);
   end Uncached_Text;

   function Render_In
     (Item   : Messages.Runtime.Runtime;
      Key    : String;
      Locale : String)
      return String
   is
      Args   : Messages.Arguments.Arguments;
      Result : constant Messages.Result.Render_Result :=
        Messages.Runtime.Render (Item => Item, Locale => Locale, Key => Key, Arguments => Args);
   begin
      if Result.Status = Messages.Result.Success then
         return Messages.Result.Output_Text (Result.Text);
      end if;
      return Key;
   end Render_In;

   function Regional_Text
     (Item   : Messages.Runtime.Runtime;
      Key    : String;
      Locale : String)
      return String
   is
      Rendered : constant String := Render_In (Item, Key, Locale);
   begin
      for Index in Locale'Range loop
         if Locale (Index) = '-' then
            declare
               Language : constant String := Locale (Locale'First .. Index - 1);
               Found    : constant Messages.Runtime.Resolve_Result := Messages.Runtime.Resolve (Item, Locale, Key);
               Resolver : constant String :=
                 Files.Text_Case.To_Lower_Ascii (Messages.Runtime.Resolved_Locale (Found));
               --  A catalog more specific than the language's (the region's,
               --  or a script's in between) holds the key.
               Regional : constant Boolean :=
                 Messages.Runtime."=" (Found.Status, Messages.Runtime.Found)
                 and then Resolver'Length > Language'Length
                 and then Resolver (Resolver'First .. Resolver'First + Language'Length)
                            = Files.Text_Case.To_Lower_Ascii (Language) & '-';
            begin
               if Regional then
                  return Rendered;
               end if;
               declare
                  Language_Rendered : constant String := Render_In (Item, Key, Language);
               begin
                  --  The language has no message either: whatever the chain
                  --  gave (the default's), or Key.
                  return (if Language_Rendered = Key then Rendered else Language_Rendered);
               end;
            end;
         end if;
      end loop;

      return Rendered;
   end Regional_Text;

   function Humanize_Available return Boolean is
   begin
      Ensure_Initialized;
      return Humanize_Loaded;
   end Humanize_Available;

   function Humanize_Context (Locale : String := "") return Humanize.Contexts.Context is
      Effective_Locale : constant String :=
        (if Locale'Length = 0 then System_Locale else Normalize_Locale (Locale));
   begin
      Ensure_Initialized;
      Load_Locale (Effective_Locale);
      return Humanize.Contexts.Create (Runtime'Access, Effective_Locale);
   end Humanize_Context;

   function Count_Text
     (Key    : String;
      Count  : Natural;
      Locale : String := "")
      return String
   is
      Effective_Locale : constant String :=
        (if Locale'Length = 0 then System_Locale else Normalize_Locale (Locale));

      function Language (Tag : String) return String is
      begin
         for Index in Tag'Range loop
            if Tag (Index) = '-' or else Tag (Index) = '_' then
               return Files.Text_Case.To_Lower_Ascii (Tag (Tag'First .. Index - 1));
            end if;
         end loop;
         return Files.Text_Case.To_Lower_Ascii (Tag);
      end Language;
   begin
      Ensure_Initialized;
      Load_Locale (Effective_Locale);
      if not Available then
         return "";
      end if;
      declare
         Found : constant Messages.Runtime.Resolve_Result :=
           Messages.Runtime.Resolve (Runtime, Effective_Locale, Key);
         use type Messages.Runtime.Resolve_Status;
      begin
         if Found.Status /= Messages.Runtime.Found
           or else Language (Messages.Runtime.Resolved_Locale (Found)) /= Language (Effective_Locale)
         then
            return "";
         end if;
      end;
      declare
         Args   : Messages.Arguments.Arguments;
         Result : Messages.Result.Render_Result;
      begin
         Messages.Arguments.Set_Integer (Args, "count", Long_Long_Integer (Count));
         Result := Messages.Runtime.Render (Runtime, Effective_Locale, Key, Args);
         return
           (if Result.Status = Messages.Result.Success
            then Messages.Result.Output_Text (Result.Text) else "");
      end;
   end Count_Text;

   function Text
     (Key       : String;
      Arguments : Argument_List;
      Locale    : String := "")
      return String
   is
      Effective_Locale : constant String :=
        (if Locale'Length = 0 then System_Locale else Normalize_Locale (Locale));
      Args   : Messages.Arguments.Arguments;
      Result : Messages.Result.Render_Result;
   begin
      Ensure_Initialized;
      Load_Locale (Effective_Locale);
      if not Available then
         return Key;
      end if;
      for Item of Arguments loop
         Messages.Arguments.Set (Args, To_String (Item.Name), To_String (Item.Value));
      end loop;
      Result := Messages.Runtime.Render (Runtime, Effective_Locale, Key, Args);
      return
        (if Result.Status = Messages.Result.Success
         then Messages.Result.Output_Text (Result.Text) else Key);
   end Text;

   function Label_Value
     (Label  : String;
      Value  : String;
      Locale : String := "")
      return String is
     (Text
        ("format.label_value",
         Argument_List'
           [(To_Unbounded_String ("label"), To_Unbounded_String (Label)),
            (To_Unbounded_String ("value"), To_Unbounded_String (Value))],
         Locale));

   function Joined
     (Key    : String;
      First  : String;
      Second : String)
      return String is
     (Text
        (Key,
         Argument_List'
           [(To_Unbounded_String ("first"), To_Unbounded_String (First)),
            (To_Unbounded_String ("second"), To_Unbounded_String (Second))]));

   function Text
     (Key    : String;
      Name   : String;
      Value  : String;
      Locale : String := "")
      return String is
     (Text (Key, Argument_List'[1 => (To_Unbounded_String (Name), To_Unbounded_String (Value))], Locale));

end Files.Localization;
