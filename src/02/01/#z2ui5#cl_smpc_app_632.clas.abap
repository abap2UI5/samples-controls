" @keywords illustratedmessage illustrated message sap.m illustratedmessageincardnoemail card header
" @summary IllustratedMessage as content of sap.f.Card. 'NoEmail' illustration type is being used for the Illustrated Message.
" @origin sap.m.sample.IllustratedMessageInCardNoEmail - https://sdk.openui5.org/entity/sap.m.IllustratedMessage/sample/sap.m.sample.IllustratedMessageInCardNoEmail (evidence: live 2026-11-15 - part of a collective run)
CLASS /z2ui5/cl_smpc_app_632 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_632 IMPLEMENTATION.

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
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`
        )->a( n = `xmlns`      v = `sap.m`
        )->a( n = `xmlns:f`    v = `sap.f`
        )->a( n = `xmlns:card` v = `sap.f.cards`
        )->a( n = `height`     v = `100%`

        )->ele( n = `Card` ns = `f`
            )->a( n = `width` v = `300px`
            )->a( n = `class` v = `sapUiSmallMarginBegin sapUiSmallMarginTop`

            )->ele( n = `header` ns = `f`
                )->tag( n = `Header` ns = `card`
                    )->a( n = `title` v = `Inbox`

            )->end(
            )->ele( n = `content` ns = `f`
                )->tag( `IllustratedMessage`
                    )->a( n = `illustrationType` v = `sapIllus-NoMail` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
