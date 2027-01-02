" @keywords splitter sap.ui.layout splitter3 app text splitterlayoutdata
" @summary Simple splitter example with two content areas that cannot be resized
" @origin sap.ui.layout.sample.Splitter3 - https://sdk.openui5.org/entity/sap.ui.layout.Splitter/sample/sap.ui.layout.sample.Splitter3 (evidence: live 2026-11-15 - part of a collective run)
CLASS /z2ui5/cl_smpc_app_339 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_339 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( n = `View` ns = `mvc`
        )->a( n = `displayBlock` v = `true`
        )->a( n = `xmlns:l`      v = `sap.ui.layout`
        )->a( n = `xmlns:mvc`    v = `sap.ui.core.mvc`
        )->a( n = `xmlns`        v = `sap.m`

        )->ele( `App`
            )->ele( n = `Splitter` ns = `l`

                )->ele( `Text`
                    )->a( n = `text` v = `Content 1`

                    )->ele( `layoutData`
                        )->tag( n = `SplitterLayoutData` ns = `l`
                            )->a( n = `size`      v = `30%`
                            )->a( n = `resizable` v = `false`

                    )->end(
                )->end(
                )->ele( `Text`
                    )->a( n = `text` v = `Content 2`

                    )->ele( `layoutData`
                        )->tag( n = `SplitterLayoutData` ns = `l`
                            )->a( n = `size` v = `auto` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
