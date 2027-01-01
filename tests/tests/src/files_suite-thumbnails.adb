with Files.Preference_Types;
with Files.Operations;
with Files.File_System.Thumbnails;
with Files.Items;
with Files.File_Identities.Testing;
with Files.Jobs.Process;
with Files.Job_Payloads;
with Ada.Calendar;
with Ada.Calendar.Formatting;
with Ada.Directories;
with Ada.Environment_Variables;
with Interfaces;
with Files.Quick_Look;
with Ada.Streams;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;
with Project_Tools.Files;
with GNAT.OS_Lib;
with Textrender.Fonts;
with Zlib;
with Hostkit.Host;
with Files.Commands;
with Files.Controller;
with Files.File_System;
with Files.Model;
with Files.Model.Selection;
with Hostkit.Fs;
with Hostkit.Metadata;
with Files.Rendering;
with Guikit.Vulkan;
with Files.Settings;
with Guikit.Shared_Bytes;
with Files.Types;
with Files_Suite.Support;
with Files_Suite.Operations_Support;
with Files_Suite.Support.Timing;
with Files_Suite.Support.Images;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;

package body Files_Suite.Thumbnails is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use type Hostkit.Host.Kind;
   use type Files.Commands.Command_Id;
   use type Files.File_System.Thumbnails.Thumbnail_Status;
   use type Interfaces.Unsigned_8;
   use type Textrender.Fonts.Load_Result;
   use type Files.Preference_Types.View_Mode;
   use Files_Suite.Support;
   use Files_Suite.Support.Models;
   use Files_Suite.Support.Disk;
   use Files_Suite.Support.Images;
   use Files_Suite.Support.Timing;
   use Files_Suite.Operations_Support;

   type Thumbnails_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Thumbnails_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Thumbnails_Test_Case);

   procedure Test_Navigation_Defers_Thumbnails (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Startup_Shows_Loaded_Folder (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Plain_Listing_Makes_No_Thumbnails (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Netpbm_Fields (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Thumbnail_Generation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Png_Thumbnail_Decoding (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Directory_Load_Thumbnails (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Folders_Marked (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Git_Marks (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Text_Pages (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Pictures_Laid_Out (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Embedded_Pictures (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Packed_Texts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Types_By_Content (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Pdf_Pages (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Quick_Look_Pages (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Quick_Look_Sound (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Quick_Look_Film (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Video_Frames (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Thumbnail_Cache_Entries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Thumbnail_Command_Rendering (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_File_Icon_Halves_Meet (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Thumbnail_Cache_Is_Per_User (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Thumbnail_Cache_Is_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_An_Unwritable_Thumbnail_Fails_Cleanly (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Thumbnail_Cache_Prune_Past_Cap (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Thumbnail_Listing_Counts_Thumbnails (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Decode_Emoji_Png_From_Font (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Image_Header_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Png_Row_Filters (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Thumbnails_For_Mixed_Selection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Turning_Keeps_Every_Pixel (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Oversized_Image_File_Refused (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Quick_Look_Cut_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Quick_Look_Decodes_Off_Thread (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Thumbnail_Transport_Budget (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Explicit_Thumbnail_Survives_The_Listing (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Thumbnails_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("files thumbnails and previews");
   end Name;

   overriding procedure Register_Tests (T : in out Thumbnails_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Thumbnail_Generation'Access, "thumbnail generation writes safe owner-only cache artifacts");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Png_Thumbnail_Decoding'Access, "PNG thumbnails decode, bound inflate and composite transparency");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Directory_Load_Thumbnails'Access, "the generating listing auto-generates image thumbnails");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Empty_Folders_Marked'Access, "the background listing shows an empty folder as empty");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Git_Marks'Access, "the background listing marks each item's git state");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Text_Pages'Access, "a text file's thumbnail is a page of its first lines");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Pictures_Laid_Out'Access,
         "raw photos, drawings, scenes, office documents and comic books show the picture they hold");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Packed_Texts'Access,
         "Quick Look reads the text of books and documents and what archives hold");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Embedded_Pictures'Access,
         "music, e-books, drawings and models show the picture they hold; Quick Look does too");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Types_By_Content'Access,
         "a file without an extension is typed by its content; a document shows its own picture");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Pdf_Pages'Access, "a PDF's thumbnail is its first page; a false .pdf keeps its icon");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Quick_Look_Pages'Access, "quick look shows, turns and searches a PDF's pages");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Quick_Look_Sound'Access, "quick look plays a music file");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Quick_Look_Film'Access, "quick look plays a film");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Video_Frames'Access, "a video's thumbnail is one of its frames; an unplayable one keeps its icon");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Thumbnail_Cache_Entries'Access, "thumbnail cache entries are validated when loaded");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Thumbnail_Command_Rendering'Access, "thumbnail command output reaches the large-icons atlas only");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_File_Icon_Halves_Meet'Access,
         "a file icon's two page rectangles meet with no gap in every view mode");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Thumbnail_Cache_Is_Per_User'Access,
         "the thumbnail cache lands in this host's user cache, not the browsed folder");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Thumbnail_Cache_Is_Bounded'Access,
         "the thumbnail cache is pruned to its budget, oldest first");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_An_Unwritable_Thumbnail_Fails_Cleanly'Access,
         "a thumbnail the disk will not take fails as a thumbnail failure and leaves no temporary");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Thumbnail_Cache_Prune_Past_Cap'Access,
         "a thumbnail cache holding more than the prune cap is still pruned, back under the cap and the budget");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Thumbnail_Listing_Counts_Thumbnails'Access,
         "a thumbnail cache listing counts only thumbnails against its cap");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Quick_Look_Decodes_Off_Thread'Access,
         "Quick Look decodes its image off the UI thread and drops what is no longer previewed");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Thumbnail_Transport_Budget'Access, "a refresh carries thumbnails only up to its pixel budget");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Image_Header_Bytes'Access,
         "image headers: big-endian sizes clamp, and a PNG needs IHDR first");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Oversized_Image_File_Refused'Access,
         "an image file whose header declares more than the source bounds is refused before decoding");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Quick_Look_Cut_Text'Access,
         "a text preview cut at the byte cap is truncated and ends on whole UTF-8 text");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Decode_Emoji_Png_From_Font'Access,
         "a real colour emoji picture decodes out of a real font");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Explicit_Thumbnail_Survives_The_Listing'Access,
         "a thumbnail generated for a non-image item is still shown when the directory is listed");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Navigation_Defers_Thumbnails'Access,
         "opening a folder never waits on new thumbnails: a background listing makes them");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Startup_Shows_Loaded_Folder'Access,
         "a startup folder is shown as navigation shows one: thumbnails owed, signature kept, trash known");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Plain_Listing_Makes_No_Thumbnails'Access,
         "a plain directory listing decodes no image and writes no thumbnail cache file");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Netpbm_Fields'Access,
         "the Netpbm reader splits fields, refuses bad numbers and scales samples");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Png_Row_Filters'Access,
         "PNG decoding undoes the Sub, Up, Average and Paeth row filters exactly, in RGB and RGBA");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Thumbnails_For_Mixed_Selection'Access,
         "Generate Thumbnails over folders and images makes every image's thumbnail, and fails only with none");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Turning_Keeps_Every_Pixel'Access, "a turned picture keeps every pixel");
   end Register_Tests;

   procedure Test_Thumbnail_Generation (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Png_Thumbnail_Decoding (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Directory_Load_Thumbnails (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Empty_Folders_Marked (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Git_Marks (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Text_Pages (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Pictures_Laid_Out (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Embedded_Pictures (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Packed_Texts (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Types_By_Content (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Pdf_Pages (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Quick_Look_Pages (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Quick_Look_Sound (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Quick_Look_Film (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Video_Frames (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Thumbnail_Cache_Entries (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Thumbnail_Command_Rendering (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_File_Icon_Halves_Meet (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   --  Thumbnails are a regenerable per-user cache and belong in the user's cache
   --  area. The resolver consulted only XDG_CACHE_HOME and HOME, and on Windows
   --  neither is normally set, so it fell through to its last resort: a hidden
   --  .files-thumbnails directory written into whichever folder was being
   --  browsed -- in the user's own data, and listed back to them. The guard that
   --  matters on every host is the last assertion: given somewhere to put a
   --  cache, it never picks the browsed folder.
   --  The cache used to grow without limit: nothing ever deleted a thumbnail,
   --  so it kept one file per image ever browsed, plus every orphan whose source
   --  had since been renamed or deleted.
   --  The permission column takes the execute bit from the item's Kind instead
   --  of asking the host a second time, which is only sound while the
   --  classifiers keep implying it. This is what notices if that stops being
   --  true: without it the column would quietly disagree with the filesystem.
   --  The listing reads the thumbnail cache's own directory once instead of
   --  stat-ing a cache path per entry. The tempting cheaper version -- ask "is
   --  this an image?" first and skip the lookup when it is not -- is wrong, and
   --  this is the case that makes it wrong: Generate_Selected_Thumbnails has no
   --  image gate, so the thumbnail command will happily produce one for a text
   --  file, and the listing has to keep showing it. Reading what is actually in
   --  the cache keeps that true; guessing from the filetype would not.
   procedure Test_Explicit_Thumbnail_Survives_The_Listing (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   --  Decode a real colour emoji picture out of a real font.
   --
   --  Textrender reads where the picture is and hands out the bytes; this is the
   --  other side of that seam, and until it worked the colour glyph path had only
   --  ever been driven by a stub returning a known pattern. The bytes here are
   --  whatever Noto Color Emoji actually contains.
   --
   --  Skipped when the font is not installed, so a missing font is not a failure.
   procedure Test_Decode_Emoji_Png_From_Font (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Image_Header_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Png_Row_Filters (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Oversized_Image_File_Refused (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Quick_Look_Cut_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Quick_Look_Decodes_Off_Thread (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Thumbnail_Transport_Budget (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Thumbnail_Cache_Is_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_An_Unwritable_Thumbnail_Fails_Cleanly (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Thumbnail_Cache_Prune_Past_Cap (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Thumbnail_Listing_Counts_Thumbnails (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Thumbnail_Cache_Is_Per_User (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Navigation_Defers_Thumbnails (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Startup_Shows_Loaded_Folder (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Plain_Listing_Makes_No_Thumbnails (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Netpbm_Fields (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Thumbnails_For_Mixed_Selection (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Turning_Keeps_Every_Pixel (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Thumbnails_Test_Case));
      return Result;
   end Suite;

end Files_Suite.Thumbnails;
