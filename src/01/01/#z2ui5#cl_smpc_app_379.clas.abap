" @keywords icontabbar icon tab bar sap.m icontabbarinlinemode icontabfilter text
" @summary In this example, the Icon Tab Bar tabs display the text and the count in one line.
" @origin sap.m.sample.IconTabBarInlineMode - https://sdk.openui5.org/entity/sap.m.IconTabBar/sample/sap.m.sample.IconTabBarInlineMode (evidence: live 2026-11-15 - part of a collective run)
CLASS /z2ui5/cl_smpc_app_379 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_379 IMPLEMENTATION.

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
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`
        )->a( n = `xmlns`     v = `sap.m`

        )->ele( `IconTabBar`
            )->a( n = `id`         v = `idIconTabBarInlineMode`
            )->a( n = `headerMode` v = `Inline`
            " device> exposes raw sap.ui.Device, so !phone expresses the
            " demo kit helper model's isNoPhone (app 030 precedent)
            )->a( n = `expanded`   v = `{= !${device>/system/phone} }`
            )->a( n = `class`      v = `sapUiResponsiveContentPadding`

            )->ele( `items`
                )->ele( `IconTabFilter`
                    )->a( n = `text`  v = `Info`
                    )->a( n = `key`   v = `info`
                    )->a( n = `count` v = `3`

                    )->tag( `Text`
                        )->a( n = `text` v = `Info content goes here ...`

                )->end(
                )->ele( `IconTabFilter`
                    )->a( n = `text`  v = `Attachments`
                    )->a( n = `key`   v = `attachments`
                    )->a( n = `count` v = `4321`

                    )->tag( `Text`
                        )->a( n = `text` v = `Attachments go here ...`

                )->end(
                )->ele( `IconTabFilter`
                    )->a( n = `text`  v = `Notes`
                    )->a( n = `key`   v = `notes`
                    )->a( n = `count` v = `333`

                    )->tag( `Text`
                        )->a( n = `text` v = `Notes go here ...`

                )->end(
                )->ele( `IconTabFilter`
                    )->a( n = `text`  v = `People`
                    )->a( n = `key`   v = `people`
                    )->a( n = `count` v = `34`

                    )->tag( `Text`
                        )->a( n = `text` v = `People content goes here ...` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
