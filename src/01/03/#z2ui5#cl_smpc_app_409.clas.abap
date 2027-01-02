" @keywords blockbase block base sap.uxap blockbaseblockinblock html objectpagelayout objectpageheader objectpagesection objectpagesubsection vbox title
" @summary Uses a block in a view of another block
" @origin sap.uxap.sample.BlockBaseBlockInBlock - https://sdk.openui5.org/entity/sap.uxap.BlockBase/sample/sap.uxap.sample.BlockBaseBlockInBlock (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_409 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_details,
        vendorname TYPE string,
        city       TYPE string,
      END OF ty_s_details.
    TYPES:
      BEGIN OF ty_s_vendor,
        details TYPE ty_s_details,
      END OF ty_s_vendor.

    DATA vendor TYPE ty_s_vendor.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_409 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_init( ) IS NOT INITIAL.
      model_init( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    " the inline styles of the two block views' html:div, as a core:HTML style
    " tag (braces escaped as \{ \}, the view parser reads them as a binding).
    " display and box-sizing restore the plain div behaviour on the m:VBox
    DATA css TYPE string.
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    css = `<style>.outerBlock,.innerBlock\{display:block;box-sizing:content-box\}` &&
                `.outerBlock\{height:24em;background-color:#A9EAFF\}` &&
                `.innerBlock\{height:16em;background-color:#E3F2FD;margin:1em;padding:1em\}</style>`.

    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    " Block->content inlining: the blocks aggregation holds the custom BlockBase
    " blockinblock:Block, whose view instantiates a second BlockBase
    " sample:InnerBlock. Each block view is one html:div, and a core:HTML cannot
    " wrap controls, so each div is an m:VBox here. The ModelMapping chain
    " jsonModel>/Vendor -> FirstBlock>Details -> NameDisplay is resolved to the
    " path in the one default model (see sidecar)
    view->ele( n = `View` ns = `mvc`
        )->a( n = `height`     v = `100%`
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`
        )->a( n = `xmlns`      v = `sap.uxap`
        )->a( n = `xmlns:core` v = `sap.ui.core`
        )->a( n = `xmlns:m`    v = `sap.m`

        )->tag( n = `HTML` ns = `core`
            )->a( n = `content` v = css

        )->ele( `ObjectPageLayout`
            )->a( n = `id`                 v = `ObjectPageLayout`
            )->a( n = `upperCaseAnchorBar` v = `false`

            )->ele( `headerTitle`
                )->tag( `ObjectPageHeader`
                    )->a( n = `objectTitle` v = `Block in Block`

            )->end(

            )->ele( `sections`
                )->ele( `ObjectPageSection`
                    )->a( n = `titleUppercase` v = `false`
                    )->a( n = `title`          v = `example`

                    )->ele( `subSections`
                        )->ele( `ObjectPageSubSection`
                            )->a( n = `title`          v = `Example`
                            )->a( n = `titleUppercase` v = `false`

                            )->ele( `blocks`
                                )->ele( n = `VBox` ns = `m`
                                    )->a( n = `id`         v = `block`
                                    )->a( n = `class`      v = `outerBlock`
                                    )->a( n = `renderType` v = `Bare`

                                    )->ele( n = `VBox` ns = `m`
                                        )->a( n = `id`         v = `vendorName`
                                        )->a( n = `class`      v = `innerBlock`
                                        )->a( n = `renderType` v = `Bare`

                                        )->tag( n = `Title` ns = `m`
                                            )->a( n = `text`  v = `Inner block (nested)`
                                            )->a( n = `level` v = `H4`
                                        )->tag( n = `Text`  ns = `m`
                                            )->a( n = `text` v = |Vendor: { client->_bind( vendor-details-vendorname ) }, { client->_bind( vendor-details-city ) }| ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD model_init.

    CLEAR vendor.
    CLEAR vendor-details.
    vendor-details-vendorname = `Robotech Supplies Ltd.`.
    vendor-details-city = `Walldorf`.

  ENDMETHOD.

ENDCLASS.
